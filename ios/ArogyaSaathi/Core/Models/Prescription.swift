import SwiftUI

// MARK: - Backend models (match main.py /read-prescription)

struct Medicine: Codable, Identifiable, Hashable {
    var id: String { name + times.joined() }
    let name: String
    let purpose: String
    let dose: String
    let times: [String]            // 24h, e.g. ["08:00", "20:00"]
    let withFood: String           // before | after | any | unknown
    let durationDays: Int?
    let explanationLocal: String   // in the language the photo was read in
}

struct Prescription: Codable, Hashable {
    let medicines: [Medicine]
    let unclearItems: [String]
    let warning: String
}

// MARK: - Dose times as pictures (sunrise, sun, sunset, moon)

enum DoseSlot: Int, CaseIterable, Codable, Comparable {
    case morning, afternoon, evening, night

    static func < (a: DoseSlot, b: DoseSlot) -> Bool { a.rawValue < b.rawValue }

    static func of(_ time: String) -> DoseSlot? {
        guard let hour = Int(time.split(separator: ":").first ?? "") else { return nil }
        switch hour {
        case 4..<11: return .morning
        case 11..<16: return .afternoon
        case 16..<20: return .evening
        case 0..<4, 20..<24: return .night
        default: return nil
        }
    }

    var symbol: String {
        switch self {
        case .morning: "sunrise.fill"
        case .afternoon: "sun.max.fill"
        case .evening: "sunset.fill"
        case .night: "moon.stars.fill"
        }
    }

    var color: Color {
        switch self {
        case .morning: .orange
        case .afternoon: .yellow
        case .evening: .pink
        case .night: .indigo
        }
    }

    func label(_ lang: Language) -> String {
        switch self {
        case .morning: lang.t("Morning", "ಬೆಳಿಗ್ಗೆ", "सुबह")
        case .afternoon: lang.t("Afternoon", "ಮಧ್ಯಾಹ್ನ", "दोपहर")
        case .evening: lang.t("Evening", "ಸಂಜೆ", "शाम")
        case .night: lang.t("Night", "ರಾತ್ರಿ", "रात")
        }
    }
}

// MARK: - Medicine helpers for the UI

extension Medicine {
    private var form: String {
        let s = (name + " " + dose).lowercased()
        if s.contains("inj") { return "injection" }
        if s.contains("drop") { return "drops" }
        if s.contains("syrup") || s.contains("syp") || s.contains("susp") || s.contains(" ml") { return "syrup" }
        if s.contains("cream") || s.contains("oint") || s.contains("gel") { return "cream" }
        if s.contains("cap") { return "capsule" }
        return "tablet"
    }

    var formSymbol: String {
        switch form {
        case "injection": "syringe.fill"
        case "drops": "eyedropper.halffull"
        case "syrup": "drop.fill"
        case "cream": "bandage.fill"
        case "capsule": "capsule.portrait.fill"
        default: "pills.fill"
        }
    }

    func formName(_ lang: Language) -> String {
        switch form {
        case "injection": lang.t("Injection", "ಚುಚ್ಚುಮದ್ದು", "इंजेक्शन")
        case "drops": lang.t("Drops", "ಹನಿಗಳು", "बूँदें")
        case "syrup": lang.t("Syrup", "ಸಿರಪ್", "सिरप")
        case "cream": lang.t("Cream", "ಮುಲಾಮು", "मलहम")
        case "capsule": lang.t("Capsule", "ಕ್ಯಾಪ್ಸೂಲ್", "कैप्सूल")
        default: lang.t("Tablet", "ಮಾತ್ರೆ", "गोली")
        }
    }

    func time(in slot: DoseSlot) -> String? { times.first { DoseSlot.of($0) == slot } }
    var otherTimes: [String] { times.filter { DoseSlot.of($0) == nil } }

    func food(_ lang: Language) -> (text: String, symbol: String) {
        switch withFood {
        case "before": (lang.t("Before food", "ಊಟದ ಮೊದಲು", "खाने से पहले"), "fork.knife")
        case "after": (lang.t("After food", "ಊಟದ ನಂತರ", "खाने के बाद"), "fork.knife")
        case "any": (lang.t("Any time", "ಯಾವಾಗ ಬೇಕಾದರೂ", "कभी भी"), "checkmark.circle")
        default: (lang.t("Ask your doctor about food", "ಊಟದ ಬಗ್ಗೆ ವೈದ್ಯರನ್ನು ಕೇಳಿ", "खाने के बारे में डॉक्टर से पूछें"), "questionmark.circle")
        }
    }

    /// False once the course (duration_days from the day it was scanned) is over.
    func isActive(on day: Date, since start: Date) -> Bool {
        guard let days = durationDays else { return true }
        let cal = Calendar.current
        let elapsed = cal.dateComponents([.day], from: cal.startOfDay(for: start), to: cal.startOfDay(for: day)).day ?? 0
        return elapsed >= 0 && elapsed < days
    }

    /// "Amoxicillin: morning, night, after food" in the patient's language.
    func spokenSchedule(_ lang: Language) -> String {
        let slots = times.compactMap(DoseSlot.of).map { $0.label(lang) }
        return "\(name): " + (slots + [food(lang).text]).joined(separator: ", ")
    }
}
