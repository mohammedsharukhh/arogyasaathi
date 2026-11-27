import Foundation
import Observation

/// Teach-back: record the patient explaining her medicines, have Gemini Decision 1 check each one.
@MainActor @Observable
final class TeachBackViewModel {
    enum Phase: Equatable { case idle, recording, checking, done(TeachBackResult), failed(String) }

    private(set) var phase: Phase = .idle
    private let recorder = AudioRecorder()

    /// False when the microphone is not allowed.
    func startRecording() async -> Bool {
        let ok = await recorder.start()
        phase = ok ? .recording : .idle
        return ok
    }

    func stopAndCheck(medicines: [Medicine], lang: Language, api: API) async -> TeachBackResult? {
        guard let data = recorder.stop() else {
            phase = .failed(lang.t("Recording failed. Please try again.", "ರೆಕಾರ್ಡಿಂಗ್ ಆಗಲಿಲ್ಲ. ಮತ್ತೆ ಪ್ರಯತ್ನಿಸಿ.", "रिकॉर्डिंग नहीं हुई। फिर से कोशिश करें।"))
            return nil
        }
        return await check(data, mime: "audio/m4a", medicines: medicines, lang: lang, api: api)
    }

    func check(_ data: Data, mime: String, medicines: [Medicine], lang: Language, api: API) async -> TeachBackResult? {
        phase = .checking
        do {
            let r = try await api.teachBack(audio: data, mime: mime, medicines: medicines, lang: lang)
            phase = .done(r)
            return r
        } catch {
            phase = .failed(lang.t("Couldn't check. Please try again.", "ಪರೀಕ್ಷಿಸಲು ಆಗಲಿಲ್ಲ. ಮತ್ತೆ ಪ್ರಯತ್ನಿಸಿ.", "जाँच नहीं हो पाई। फिर से कोशिश करें।"))
            return nil
        }
    }

    func micDenied(_ lang: Language) {
        phase = .failed(lang.t("Please allow the microphone in Settings.", "ಸೆಟ್ಟಿಂಗ್ಸ್‌ನಲ್ಲಿ ಮೈಕ್ ಅನುಮತಿ ನೀಡಿ.", "सेटिंग्स में माइक की अनुमति दें।"))
    }

    /// What to say after checking: praise, or the schedules she missed.
    static func summary(_ r: TeachBackResult, medicines: [Medicine], lang: Language) -> String {
        guard r.heardSpeech else {
            return lang.t("We couldn't hear you. Please say it again.", "ನಮಗೆ ಕೇಳಿಸಲಿಲ್ಲ. ದಯವಿಟ್ಟು ಮತ್ತೆ ಹೇಳಿ.", "आवाज़ नहीं आई। कृपया फिर से बोलें।")
        }
        let missed = r.medicines.filter { !$0.understood && medicines.indices.contains($0.index) }
            .map { medicines[$0.index].spokenSchedule(lang) }
        if missed.isEmpty {
            return lang.t("Very good! You said everything correctly.", "ಬಹಳ ಚೆನ್ನಾಗಿದೆ! ನೀವು ಎಲ್ಲವನ್ನೂ ಸರಿಯಾಗಿ ಹೇಳಿದ್ದೀರಿ.", "बहुत बढ़िया! आपने सब सही बताया।")
        }
        return lang.t("Please remember these. ", "ಇವುಗಳನ್ನು ನೆನಪಿಡಿ. ", "इन्हें याद रखें। ") + missed.joined(separator: ". ")
    }
}
