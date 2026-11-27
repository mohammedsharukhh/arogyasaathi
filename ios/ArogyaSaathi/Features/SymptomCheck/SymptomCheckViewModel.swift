import Foundation
import Observation

struct Symptom: Identifiable, Hashable {
    let id: String          // English, sent with the local words so the model and the word list both see it
    let kannada: String
    let hindi: String
    let symbol: String
    let danger: Bool        // offline safety net: these alone mean "high"

    func label(_ lang: Language) -> String { lang.t(id.prefix(1).uppercased() + id.dropFirst(), kannada, hindi) }

    static let all: [Symptom] = [
        Symptom(id: "chest pain", kannada: "ಎದೆ ನೋವು", hindi: "सीने में दर्द", symbol: "heart.fill", danger: true),
        Symptom(id: "breathing trouble", kannada: "ಉಸಿರಾಟದ ತೊಂದರೆ", hindi: "सांस लेने में तकलीफ़", symbol: "lungs.fill", danger: true),
        Symptom(id: "heavy bleeding", kannada: "ರಕ್ತಸ್ರಾವ", hindi: "खून बहना", symbol: "drop.fill", danger: true),
        Symptom(id: "fainting", kannada: "ಮೂರ್ಛೆ", hindi: "बेहोशी", symbol: "figure.fall", danger: true),
        Symptom(id: "fits", kannada: "ಸೆಳೆತ", hindi: "दौरा", symbol: "bolt.heart.fill", danger: true),
        Symptom(id: "very high fever", kannada: "ತುಂಬಾ ಜ್ವರ", hindi: "तेज़ बुखार", symbol: "thermometer.high", danger: true),
        Symptom(id: "headache", kannada: "ತಲೆನೋವು", hindi: "सिरदर्द", symbol: "brain.head.profile", danger: false),
        Symptom(id: "cough", kannada: "ಕೆಮ್ಮು", hindi: "खांसी", symbol: "wind", danger: false),
        Symptom(id: "tiredness", kannada: "ಸುಸ್ತು", hindi: "कमज़ोरी", symbol: "bed.double.fill", danger: false),
    ]
}

/// Red-flag check: Gemini Decision 1 on the server; offline, the danger list alone decides.
@MainActor @Observable
final class SymptomCheckViewModel {
    var picked: Set<Symptom> = []
    var note = ""
    private(set) var isChecking = false
    private(set) var result: SymptomCheck?

    func text(_ lang: Language) -> String {
        (picked.sorted { $0.id < $1.id }.map { "\($0.label(lang)) (\($0.id))" } + [note])
            .filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
            .joined(separator: ", ")
    }

    func toggle(_ s: Symptom) {
        if picked.contains(s) { picked.remove(s) } else { picked.insert(s) }
    }

    func reset() {
        picked = []
        note = ""
        result = nil
    }

    func check(lang: Language, api: API) async {
        isChecking = true
        defer { isChecking = false }
        do {
            result = try await api.checkSymptoms(text(lang), lang: lang)
        } catch {
            // Offline: the danger list alone decides; anything else goes to the ASHA, never "fine".
            let danger = picked.contains(where: \.danger)
                || Symptom.all.filter(\.danger).contains { note.localizedCaseInsensitiveContains($0.label(lang)) || note.localizedCaseInsensitiveContains($0.id) }
            result = SymptomCheck(
                risk: danger ? "high" : "medium", confidence: 1,
                adviceLocal: danger
                    ? lang.t("This is a danger sign. Call 108 now.", "ಇದು ಅಪಾಯದ ಲಕ್ಷಣ. ಈಗಲೇ 108 ಗೆ ಕರೆ ಮಾಡಿ.", "यह खतरे का संकेत है। अभी 108 पर कॉल करें।")
                    : lang.t("No internet. Please call your ASHA worker.", "ಇಂಟರ್ನೆಟ್ ಇಲ್ಲ. ದಯವಿಟ್ಟು ನಿಮ್ಮ ಆಶಾ ಕಾರ್ಯಕರ್ತೆಗೆ ಕರೆ ಮಾಡಿ.", "इंटरनेट नहीं है। कृपया अपनी आशा दीदी को फ़ोन करें।"),
                alertSent: false, decidedBy: "offline", latencyMs: 0)
        }
    }
}
