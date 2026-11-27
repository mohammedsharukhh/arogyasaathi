import AVFoundation
import SwiftUI

/// Speaks text aloud: Gemini's natural voice first (good Kannada/Hindi), the phone's own voice if offline.
/// One item plays at a time; views compare `playingID` / `loadingID` with their own id.
@MainActor
final class Speaker: NSObject, ObservableObject, AVSpeechSynthesizerDelegate, AVAudioPlayerDelegate {
    @Published private(set) var playingID: String?
    @Published private(set) var loadingID: String?
    private let synth = AVSpeechSynthesizer()
    private var player: AVAudioPlayer?
    private var cache: [String: Data] = [:]   // shortcut: unbounded, fine for one prescription per session

    override init() {
        super.init()
        synth.delegate = self
    }

    /// Tap once to play, tap again to stop.
    func toggle(_ text: String, id: String, lang: Language, api: API) async {
        if playingID == id || loadingID == id { stop(); return }
        stop()
        loadingID = id
        await AudioSession.activate(.playback, mode: .spokenAudio)   // .playback: plays even on silent
        let key = lang.rawValue + "|" + text
        var wav = cache[key]
        if wav == nil { wav = try? await api.speak(text, lang: lang) }
        guard loadingID == id else { return }   // stopped, or another item tapped, while loading
        loadingID = nil
        if let wav, let p = try? AVAudioPlayer(data: wav) {
            cache[key] = wav
            player = p
            p.delegate = self
            p.play()
            playingID = id
        } else if let voice = Self.mostNaturalVoice(for: lang) {
            let u = AVSpeechUtterance(string: text)
            u.voice = voice
            u.rate = AVSpeechUtteranceDefaultSpeechRate * 0.9   // a touch slower than normal, still natural
            synth.speak(u)
            playingID = id
        }
    }

    /// Offline fallback: the best-sounding voice installed for this language (Premium > Enhanced > default).
    private static func mostNaturalVoice(for lang: Language) -> AVSpeechSynthesisVoice? {
        AVSpeechSynthesisVoice.speechVoices()
            .filter { $0.language == lang.voiceCode }
            .max { $0.quality.rawValue < $1.quality.rawValue }
            ?? AVSpeechSynthesisVoice(language: lang.voiceCode)
    }

    func stop() {
        loadingID = nil
        playingID = nil
        synth.stopSpeaking(at: .immediate)
        player?.stop()
    }

    nonisolated func speechSynthesizer(_ s: AVSpeechSynthesizer, didFinish u: AVSpeechUtterance) {
        Task { @MainActor in self.playingID = nil }
    }

    nonisolated func audioPlayerDidFinishPlaying(_ p: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor in self.playingID = nil }
    }
}

/// Sets up and activates the shared audio session without blocking the main thread:
/// activation can take hundreds of milliseconds while iOS negotiates audio routes.
enum AudioSession {
    static func activate(_ category: AVAudioSession.Category, mode: AVAudioSession.Mode,
                         options: AVAudioSession.CategoryOptions = []) async {
        await Task.detached(priority: .userInitiated) {
            try? AVAudioSession.sharedInstance().setCategory(category, mode: mode, options: options)
        }.value
        if #available(iOS 27.0, *) {
            await withCheckedContinuation { (done: CheckedContinuation<Void, Never>) in
                AVAudioSession.sharedInstance().activate(options: []) { _, _ in done.resume() }
            }
        } else {
            await Task.detached(priority: .userInitiated) {
                try? AVAudioSession.sharedInstance().setActive(true)
            }.value
        }
    }
}
