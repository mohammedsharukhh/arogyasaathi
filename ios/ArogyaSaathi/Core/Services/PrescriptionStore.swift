import Foundation
import Observation

struct SavedPrescription: Codable, Identifiable, Hashable {
    var id = UUID()
    let date: Date
    let language: Language
    let prescription: Prescription
}

/// One dose of one medicine on one day; `key` is what "taken" is stored under.
struct Dose: Identifiable, Hashable {
    let medicineIndex: Int
    let medicine: Medicine
    let time: String
    let slot: DoseSlot
    let key: String
    var id: String { key }
}

/// Saved prescriptions and which doses were taken, kept on the phone only (file protection on).
/// Photos are never stored, only what Gemini read from them.
@MainActor @Observable
final class PrescriptionStore {
    private(set) var history: [SavedPrescription] = []
    private(set) var taken: Set<String> = []
    var current: SavedPrescription? { history.first }

    private struct Snapshot: Codable { var history: [SavedPrescription]; var taken: Set<String> }
    private let url: URL

    init(fileName: String = "arogyasaathi-store.json") {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        url = dir.appendingPathComponent(fileName)
        if let data = try? Data(contentsOf: url), let snap = try? JSONDecoder().decode(Snapshot.self, from: data) {
            history = snap.history
            taken = snap.taken
        }
    }

    /// Saves a newly read prescription. Re-reading the same photo (e.g. in another language) replaces it.
    @discardableResult
    func save(_ rx: Prescription, language: Language, replacing id: UUID? = nil) -> UUID {
        if let id { history.removeAll { $0.id == id } }
        let saved = SavedPrescription(date: .now, language: language, prescription: rx)
        history.insert(saved, at: 0)
        history = Array(history.prefix(10))
        persist()
        return saved.id
    }

    func clearAll() {
        history = []
        taken = []
        persist()
    }

    // MARK: Doses

    /// Today's (or any day's) doses from the current prescription, in time order.
    func doses(on day: Date = .now) -> [Dose] {
        guard let current else { return [] }
        let dayKey = Self.dayKey(day)
        return current.prescription.medicines.enumerated().flatMap { i, med -> [Dose] in
            guard med.isActive(on: day, since: current.date) else { return [] }
            return med.times.compactMap { time in
                DoseSlot.of(time).map { Dose(medicineIndex: i, medicine: med, time: time, slot: $0,
                                             key: "\(dayKey)|\(current.id)|\(i)|\(time)") }
            }
        }
        .sorted { ($0.time, $0.medicineIndex) < ($1.time, $1.medicineIndex) }
    }

    func isTaken(_ dose: Dose) -> Bool { taken.contains(dose.key) }

    func toggle(_ dose: Dose) {
        if taken.contains(dose.key) { taken.remove(dose.key) } else { taken.insert(dose.key) }
        persist()
    }

    /// From the "Taken ✓" button on a reminder notification.
    func markTaken(medicineIndex: Int, time: String, prescriptionID: String, on day: Date = .now) {
        taken.insert("\(Self.dayKey(day))|\(prescriptionID)|\(medicineIndex)|\(time)")
        persist()
    }

    /// The earliest time today that still has untaken doses, with those doses.
    func nextDoses(now: Date = .now) -> (time: String, doses: [Dose])? {
        let clock = Self.clock(now)
        let pending = doses(on: now).filter { !isTaken($0) && $0.time >= clock }
        guard let first = pending.first else { return nil }
        return (first.time, pending.filter { $0.time == first.time })
    }

    // MARK: Plumbing

    private func persist() {
        do {
            let data = try JSONEncoder().encode(Snapshot(history: history, taken: taken))
            try data.write(to: url, options: [.atomic, .completeFileProtection])
        } catch {
            print("Saving medicines failed: \(error.localizedDescription)")
        }
    }

    private static func dayKey(_ date: Date) -> String {
        let c = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    private static func clock(_ date: Date) -> String {
        let c = Calendar.current.dateComponents([.hour, .minute], from: date)
        return String(format: "%02d:%02d", c.hour ?? 0, c.minute ?? 0)
    }
}
