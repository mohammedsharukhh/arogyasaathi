import SwiftUI

/// "Now you tell us": the patient explains how she'll take her medicines; Gemini checks each one,
/// and anything missed is explained again aloud. The score is the "understood" impact metric.
struct TeachBackCard: View {
    let medicines: [Medicine]
    @Environment(AppModel.self) private var app
    @EnvironmentObject private var speaker: Speaker
    @State private var vm = TeachBackViewModel()

    var body: some View {
        let lang = app.language
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top, spacing: 14) {
                Image(systemName: "person.wave.2.fill")
                    .font(.title2)
                    .foregroundStyle(.white)
                    .frame(width: 54, height: 54)
                    .background(Color.purple.gradient, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text(lang.t("Now you tell us", "ಈಗ ನೀವೇ ಹೇಳಿ", "अब आप बताइए")).font(.title3.bold())
                    Text(lang.t("Say how you will take your medicines. Gemini checks you understood.",
                                "ನಿಮ್ಮ ಔಷಧಿಗಳನ್ನು ಹೇಗೆ ತೆಗೆದುಕೊಳ್ಳುತ್ತೀರಿ ಎಂದು ಹೇಳಿ. ಜೆಮಿನಿ ಪರಿಶೀಲಿಸುತ್ತದೆ.",
                                "बताइए आप दवाइयाँ कैसे लेंगे। जेमिनी जाँचेगा कि आप समझ गए।"))
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }

            switch vm.phase {
            case .idle:
                micButton(lang)
            case .failed(let message):
                Label(message, systemImage: "exclamationmark.circle").font(.callout).foregroundStyle(.orange)
                micButton(lang)
            case .recording:
                Button { Task { await finish(lang) } } label: {
                    HStack(spacing: 14) {
                        Image(systemName: "stop.circle.fill").font(.largeTitle).symbolEffect(.pulse, isActive: true)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(lang.t("I'm done", "ಮುಗಿಯಿತು", "हो गया")).font(.title3.bold())
                            Text(lang.t("Listening… tap when you finish", "ಕೇಳುತ್ತಿದ್ದೇವೆ… ಮುಗಿದ ಮೇಲೆ ಒತ್ತಿ", "सुन रहे हैं… पूरा होने पर दबाएँ"))
                                .font(.footnote).opacity(0.85)
                        }
                        Spacer(minLength: 0)
                    }
                    .foregroundStyle(.white)
                    .padding(16)
                    .frame(maxWidth: .infinity, minHeight: 80)
                    .background(Theme.dangerGradient, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                }
                .buttonStyle(PressableStyle())
            case .checking:
                HStack(spacing: 12) {
                    ProgressView()
                    Text(lang.t("Gemini is checking…", "ಜೆಮಿನಿ ಪರಿಶೀಲಿಸುತ್ತಿದೆ…", "जेमिनी जाँच रहा है…")).font(.headline)
                }
                .frame(maxWidth: .infinity, minHeight: 60)
            case .done(let r):
                result(r, lang: lang)
            }
        }
        .card()
        .overlay { RoundedRectangle(cornerRadius: Theme.corner, style: .continuous).strokeBorder(Color.purple.opacity(0.25), lineWidth: 1.5) }
        #if DEBUG
        // Rehearsal: `-demoTeachBackAudio /path/to/answer.wav` checks a recorded answer without speaking.
        .task {
            if let path = UserDefaults.standard.string(forKey: "demoTeachBackAudio"), let data = FileManager.default.contents(atPath: path) {
                if let r = await vm.check(data, mime: "audio/wav", medicines: medicines, lang: app.language, api: app.api) { await say(r) }
            }
        }
        #endif
    }

    private func micButton(_ lang: Language) -> some View {
        Button {
            Task {
                speaker.stop()
                if !(await vm.startRecording()) { vm.micDenied(lang) }
            }
        } label: {
            BigButtonLabel(title: lang.t("Speak", "ಮಾತನಾಡಿ", "बोलिए"), hint: "Tap and speak", symbol: "mic.fill",
                           kind: .filled(.purple), showsChevron: false)
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel("Start speaking")
    }

    @ViewBuilder
    private func result(_ r: TeachBackResult, lang: Language) -> some View {
        if r.heardSpeech {
            let all = r.understoodCount == r.total
            HStack(spacing: 18) {
                ZStack {
                    Circle().stroke(Color.secondary.opacity(0.15), lineWidth: 10)
                    Circle()
                        .trim(from: 0, to: CGFloat(r.understoodCount) / CGFloat(max(r.total, 1)))
                        .stroke((all ? Color.green : Color.orange).gradient, style: StrokeStyle(lineWidth: 10, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    Text("\(r.understoodCount)/\(r.total)").font(.title3.bold().monospacedDigit())
                }
                .frame(width: 76, height: 76)
                VStack(alignment: .leading, spacing: 3) {
                    Text(all ? lang.t("Very good!", "ಬಹಳ ಚೆನ್ನಾಗಿದೆ!", "बहुत बढ़िया!") : lang.t("Almost there", "ಇನ್ನೂ ಸ್ವಲ್ಪ", "बस थोड़ा और"))
                        .font(.title3.bold())
                    Text(lang.t("\(r.understoodCount) of \(r.total) medicines understood",
                                "\(r.total) ರಲ್ಲಿ \(r.understoodCount) ಔಷಧಿಗಳು ಸರಿ",
                                "\(r.total) में से \(r.understoodCount) दवाइयाँ सही"))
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
                            if !item.understood { Text(med.spokenSchedule(lang)).font(.callout).foregroundStyle(.secondary) }
                        }
                        Spacer(minLength: 0)
                        if !item.understood {
                            SpeakButton(text: med.spokenSchedule(lang), id: "tb-\(item.index)", tint: .orange, diameter: 44)
                        }
                    }
                }
            }
        } else {
            Label(lang.t("We couldn't hear you. Please say it again.", "ನಮಗೆ ಕೇಳಿಸಲಿಲ್ಲ. ದಯವಿಟ್ಟು ಮತ್ತೆ ಹೇಳಿ.", "आवाज़ नहीं आई। कृपया फिर से बोलें।"),
                  systemImage: "ear.trianglebadge.exclamationmark")
                .font(.headline)
        }
        Label("Gemini Decision 1 · \(String(format: "%.1f", Double(r.latencyMs) / 1000)) s", systemImage: "sparkles")
            .font(.footnote).foregroundStyle(.secondary)
        micButton(lang)
    }

    private func finish(_ lang: Language) async {
        if let r = await vm.stopAndCheck(medicines: medicines, lang: lang, api: app.api) { await say(r) }
    }

    private func say(_ r: TeachBackResult) async {
        let text = TeachBackViewModel.summary(r, medicines: medicines, lang: app.language)
        await speaker.toggle(text, id: "tb-summary", lang: app.language, api: app.api)
    }
}
