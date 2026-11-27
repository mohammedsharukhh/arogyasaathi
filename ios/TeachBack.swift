//  Teach-back: the patient says in her own words how she will take her medicines.
//  Gemini Decision 1 checks each medicine against the prescription in about a second;
//  anything she got wrong is explained again aloud. The score is the "understood" impact metric.

import SwiftUI
import AVFoundation

@MainActor
final class TeachBackRecorder: ObservableObject {
    @Published private(set) var isRecording = false
    private var recorder: AVAudioRecorder?
    private let url = FileManager.default.temporaryDirectory.appendingPathComponent("teach-back.m4a")

    /// False when the microphone is not allowed.
    func start() async -> Bool {
        guard await AVAudioApplication.requestRecordPermission() else { return false }
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker])
        try? session.setActive(true)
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

private enum Phase { case idle, recording, checking, done(TeachBackResult), failed(String) }

struct TeachBackCard: View {
    let medicines: [Medicine]
    let lang: Language
    let api: API
    @ObservedObject var speaker: Speaker

    @StateObject private var recorder = TeachBackRecorder()
    @State private var phase: Phase = .idle

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top, spacing: 14) {
                Image(systemName: "person.wave.2.fill")
                    .font(.title2)
                    .foregroundStyle(.white)
                    .frame(width: 52, height: 52)
                    .background(Color.purple.gradient, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(lang.t("ಈಗ ನೀವೇ ಹೇಳಿ", "अब आप बताइए")).font(.title3.bold())
                    Text("Say how you will take your medicines. Gemini checks you understood.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }

            switch phase {
            case .idle:
                micButton
            case .failed(let message):
                Text(message).font(.callout).foregroundStyle(.orange)
                micButton
            case .recording:
                Button { submitRecording() } label: {
                    bigLabel(symbol: "stop.circle.fill", title: lang.t("ಮುಗಿಯಿತು", "हो गया"), subtitle: "Tap when you finish speaking")
                        .background(Color.red.gradient, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                }
                .buttonStyle(PressableStyle())
                .symbolEffect(.pulse, isActive: true)
            case .checking:
                HStack(spacing: 12) {
                    ProgressView()
                    Text(lang.t("ಕೇಳುತ್ತಿದ್ದೇವೆ…", "सुन रहे हैं…")).font(.headline)
                    Text("Gemini is checking").font(.footnote).foregroundStyle(.secondary)
                }
            case .done(let result):
                resultView(result)
            }
        }
        .padding(18)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay { RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(Color.purple.opacity(0.25), lineWidth: 1.5) }
        #if DEBUG
        // Rehearsal: launch with `-demoTeachBackAudio /path/to/answer.wav` to check a recorded answer without speaking.
        .task {
            if let path = UserDefaults.standard.string(forKey: "demoTeachBackAudio"), let data = FileManager.default.contents(atPath: path) {
                await check(data, mime: "audio/wav")
            }
        }
        #endif
    }

    // MARK: Pieces

    private var micButton: some View {
        Button {
            Task {
                speaker.stop()
                if await recorder.start() { phase = .recording } else {
                    phase = .failed(lang.t("ಮೈಕ್ ಅನುಮತಿ ಬೇಕು. ಸೆಟ್ಟಿಂಗ್ಸ್‌ನಲ್ಲಿ ಆನ್ ಮಾಡಿ.", "माइक की अनुमति चाहिए। सेटिंग्स में चालू करें।"))
                }
            }
        } label: {
            bigLabel(symbol: "mic.fill", title: lang.t("ಮಾತನಾಡಿ", "बोलिए"), subtitle: "Tap and speak")
                .background(Color.purple.gradient, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel("Start speaking")
    }

    private func bigLabel(symbol: String, title: String, subtitle: String) -> some View {
        HStack(spacing: 14) {
            Image(systemName: symbol).font(.title)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.title3.bold())
                Text(subtitle).font(.footnote).opacity(0.85)
            }
            Spacer(minLength: 0)
        }
        .foregroundStyle(.white)
        .padding(16)
        .frame(maxWidth: .infinity, minHeight: 72)
    }

    @ViewBuilder
    private func resultView(_ r: TeachBackResult) -> some View {
        if !r.heardSpeech {
            Text(lang.t("ನಮಗೆ ಕೇಳಿಸಲಿಲ್ಲ. ದಯವಿಟ್ಟು ಮತ್ತೆ ಹೇಳಿ.", "आवाज़ नहीं आई। कृपया फिर से बोलें।")).font(.headline)
        } else {
            let all = r.understoodCount == r.total
            HStack(spacing: 16) {
                Gauge(value: Double(r.understoodCount), in: 0...Double(max(r.total, 1))) {
                } currentValueLabel: {
                    Text("\(r.understoodCount)/\(r.total)").font(.headline.monospacedDigit())
                }
                .gaugeStyle(.accessoryCircularCapacity)
                .tint(all ? .green : .orange)
                .scaleEffect(1.3)
                .padding(8)
                VStack(alignment: .leading, spacing: 2) {
                    Text(all ? lang.t("ಬಹಳ ಚೆನ್ನಾಗಿದೆ!", "बहुत बढ़िया!") : lang.t("ಇವುಗಳನ್ನು ಮತ್ತೆ ಕೇಳಿ", "इन्हें फिर से सुनें"))
                        .font(.title3.bold())
                    Text(all ? "You understood every medicine" : "\(r.understoodCount) of \(r.total) medicines understood")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }
            .accessibilityElement(children: .combine)

            ForEach(r.medicines, id: \.index) { item in
                if medicines.indices.contains(item.index) {
                    let med = medicines[item.index]
                    HStack(alignment: .top, spacing: 12) {
                        Image(systemName: item.understood ? "checkmark.circle.fill" : "arrow.counterclockwise.circle.fill")
                            .font(.title2)
                            .foregroundStyle(item.understood ? .green : .orange)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(med.name).font(.headline)
                            if !item.understood { Text(correction(for: med)).font(.callout).foregroundStyle(.secondary) }
                        }
                        Spacer(minLength: 0)
                        if !item.understood {
                            Button {
                                Task { await speaker.toggle(correction(for: med), id: "tb-\(item.index)", lang: lang, api: api) }
                            } label: {
                                SpeakIcon(isLoading: speaker.loadingID == "tb-\(item.index)",
                                          isPlaying: speaker.playingID == "tb-\(item.index)", tint: .white, size: 16)
                                    .frame(width: 44, height: 44)
                                    .background(Color.orange.gradient, in: .circle)
                            }
                            .buttonStyle(PressableStyle())
                            .accessibilityLabel("Listen again to \(med.name)")
                        }
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }

        Label("Gemini Decision 1 · \(String(format: "%.1f", Double(r.latencyMs) / 1000)) s", systemImage: "sparkles")
            .font(.footnote).foregroundStyle(.secondary)
        micButton
    }

    /// "Amoxicillin: morning, night, after food" in the patient's language.
    private func correction(for med: Medicine) -> String {
        let slots = med.times.compactMap(DoseSlot.of).map { $0.label(lang) }
        return "\(med.name): " + (slots + [med.food(lang).text]).joined(separator: ", ")
    }

    private func summary(_ r: TeachBackResult) -> String {
        guard r.heardSpeech else { return lang.t("ನಮಗೆ ಕೇಳಿಸಲಿಲ್ಲ. ದಯವಿಟ್ಟು ಮತ್ತೆ ಹೇಳಿ.", "आवाज़ नहीं आई। कृपया फिर से बोलें।") }
        let missed = r.medicines.filter { !$0.understood && medicines.indices.contains($0.index) }.map { correction(for: medicines[$0.index]) }
        if missed.isEmpty { return lang.t("ಬಹಳ ಚೆನ್ನಾಗಿದೆ! ನೀವು ಎಲ್ಲವನ್ನೂ ಸರಿಯಾಗಿ ಹೇಳಿದ್ದೀರಿ.", "बहुत बढ़िया! आपने सब सही बताया।") }
        return lang.t("ಇವುಗಳನ್ನು ನೆನಪಿಡಿ. ", "इन्हें याद रखें। ") + missed.joined(separator: ". ")
    }

    // MARK: Actions

    private func submitRecording() {
        guard let data = recorder.stop() else { phase = .failed("Recording failed. Please try again."); return }
        Task { await check(data, mime: "audio/m4a") }
    }

    private func check(_ data: Data, mime: String) async {
        phase = .checking
        do {
            let r = try await api.teachBack(audio: data, mime: mime, medicines: medicines, lang: lang)
            phase = .done(r)
            await speaker.toggle(summary(r), id: "tb-summary", lang: lang, api: api)   // say the result aloud
        } catch {
            phase = .failed(lang.t("ಪರೀಕ್ಷಿಸಲು ಆಗಲಿಲ್ಲ. ಮತ್ತೆ ಪ್ರಯತ್ನಿಸಿ.", "जाँच नहीं हो पाई। फिर से कोशिश करें।"))
        }
    }
}
