import AVFoundation

/// Records the patient's teach-back answer. The recording is deleted as soon as it is read.
@MainActor
final class AudioRecorder {
    private(set) var isRecording = false
    private var recorder: AVAudioRecorder?
    private let url = FileManager.default.temporaryDirectory.appendingPathComponent("teach-back.m4a")

    /// False when the microphone is not allowed or recording could not start.
    func start() async -> Bool {
        guard await AVAudioApplication.requestRecordPermission() else { return false }
        await AudioSession.activate(.playAndRecord, mode: .default, options: [.defaultToSpeaker])
        let settings: [String: Any] = [AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: 16_000,
                                       AVNumberOfChannelsKey: 1, AVEncoderAudioQualityKey: AVAudioQuality.medium.rawValue]
        recorder = try? AVAudioRecorder(url: url, settings: settings)
        isRecording = recorder?.record(forDuration: 60) ?? false
        return isRecording
    }

    /// Returns the recording and deletes it from the phone (we never keep the patient's voice).
    func stop() -> Data? {
        recorder?.stop()
        isRecording = false
        defer { try? FileManager.default.removeItem(at: url) }
        return try? Data(contentsOf: url)
    }
}
