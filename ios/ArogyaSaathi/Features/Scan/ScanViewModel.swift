import UIKit
import Observation

/// Sends one prescription photo to Gemini and keeps the result. Re-reading in another
/// language replaces the saved copy instead of adding a new one.
@MainActor @Observable
final class ScanViewModel {
    enum Phase { case reading, result(Prescription, Language), failed(String) }

    private(set) var phase: Phase = .reading
    private(set) var successCount = 0
    let image: UIImage
    private var savedID: UUID?
    private var job: Task<Void, Never>?

    init(image: UIImage) { self.image = image }

    var phaseKey: String {
        switch phase {
        case .reading: "reading"
        case .result(_, let lang): "result-\(lang.rawValue)"
        case .failed: "failed"
        }
    }

    func start(language: Language, api: API, store: PrescriptionStore) {
        job?.cancel()
        phase = .reading
        job = Task {
            guard let jpeg = image.resized(maxSide: 1600).jpegData(compressionQuality: 0.6) else {
                phase = .failed("Could not read this image.")
                return
            }
            do {
                let rx = try await api.readPrescription(jpeg: jpeg, lang: language)
                guard !Task.isCancelled else { return }
                savedID = store.save(rx, language: language, replacing: savedID)
                phase = .result(rx, language)
                successCount += 1
            } catch {
                guard !Task.isCancelled else { return }
                phase = .failed(error.localizedDescription)
            }
        }
    }
}
