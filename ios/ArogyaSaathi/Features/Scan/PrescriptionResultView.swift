import SwiftUI

/// Everything about one prescription: medicines, voice, reminders, teach-back and help.
/// Used right after a scan and when reopening a saved prescription.
struct PrescriptionResultView: View {
    let prescription: Prescription
    let image: UIImage?
    /// The language `explanation_local` was written in (may differ from the app language for saved ones).
    let explanationLanguage: Language
    var date: Date = .now

    @Environment(AppModel.self) private var app
    @EnvironmentObject private var speaker: Speaker
    @State private var showSymptoms = false

    var body: some View {
        let lang = app.language
        let rx = prescription
        ScrollView {
            VStack(spacing: 18) {
                header(count: rx.medicines.count, lang: lang)

                if !rx.unclearItems.isEmpty { UnclearBox(items: rx.unclearItems, voiceLanguage: explanationLanguage) }

                if rx.medicines.isEmpty {
                    EmptyStateView(symbol: "pills",
                                   title: lang.t("No medicines found", "ಔಷಧಿ ಸಿಗಲಿಲ್ಲ", "कोई दवा नहीं मिली"),
                                   message: lang.t("Take the photo again, closer and in good light.",
                                                   "ಹತ್ತಿರದಿಂದ, ಬೆಳಕಿನಲ್ಲಿ ಮತ್ತೆ ಫೋಟೋ ತೆಗೆಯಿರಿ.",
                                                   "पास से और रोशनी में फिर से फोटो लें।"))
                        .card()
                } else {
                    listenAll(rx, lang: lang)
                    ForEach(Array(rx.medicines.enumerated()), id: \.offset) { i, med in
                        MedicineCard(medicine: med, index: i, voiceLanguage: explanationLanguage)
                    }
                    ReminderCard(medicines: rx.medicines)
                    TeachBackCard(medicines: rx.medicines)
                }

                if !rx.warning.isEmpty {
                    Label(rx.warning, systemImage: "heart.text.square")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 4)
                }

                Button { showSymptoms = true } label: {
                    BigButtonLabel(title: lang.t("Feeling unwell?", "ಆರೋಗ್ಯ ತೊಂದರೆ ಇದೆಯೇ?", "तबीयत ठीक नहीं है?"),
                                   hint: "Feeling unwell? Check danger signs", symbol: "stethoscope", kind: .outlined(Theme.danger))
                }
                .buttonStyle(PressableStyle())
            }
            .padding(20)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle(lang.t("Your medicines", "ನಿಮ್ಮ ಔಷಧಿಗಳು", "आपकी दवाइयाँ"))
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showSymptoms) { NavigationStack { SymptomCheckView(showsClose: true) } }
        .onDisappear { speaker.stop() }
    }

    private func header(count: Int, lang: Language) -> some View {
        HStack(spacing: 16) {
            Group {
                if let image {
                    Image(uiImage: image).resizable().scaledToFill()
                } else {
                    Image(systemName: "doc.text.fill").font(.title).foregroundStyle(Theme.brand)
                        .frame(maxWidth: .infinity, maxHeight: .infinity).background(Theme.brand.opacity(0.12))
                }
            }
            .frame(width: 72, height: 72)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(lang.t("\(count) medicines", "\(count) ಔಷಧಿಗಳು", "\(count) दवाइयाँ")).font(.largeTitle.bold())
                HStack(spacing: 6) {
                    Image(systemName: "checkmark.seal.fill").foregroundStyle(.green)
                    Text(lang.t("Read by Gemini", "ಜೆಮಿನಿ ಓದಿದೆ", "जेमिनी ने पढ़ा") + " · " + date.formatted(date: .abbreviated, time: .omitted))
                }
                .font(.subheadline)
                .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }

    private func listenAll(_ rx: Prescription, lang: Language) -> some View {
        let text = rx.medicines.map { "\($0.name). \($0.explanationLocal)" }.joined(separator: " ")
        let playing = speaker.playingID == "all"
        return Button {
            Task { await speaker.toggle(text, id: "all", lang: explanationLanguage, api: app.api) }
        } label: {
            HStack(spacing: 16) {
                SpeakIcon(isLoading: speaker.loadingID == "all", isPlaying: playing, size: 24)
                    .frame(width: 50, height: 50)
                    .background(.white.opacity(0.2), in: .circle)
                VStack(alignment: .leading, spacing: 2) {
                    Text(playing ? lang.t("Stop", "ನಿಲ್ಲಿಸಿ", "रोकें") : lang.t("Listen to all", "ಎಲ್ಲವನ್ನೂ ಕೇಳಿ", "सब सुनें"))
                        .font(.title3.bold())
                    Text(lang.t("Every medicine, read aloud", "ಎಲ್ಲ ಔಷಧಿಗಳನ್ನು ಜೋರಾಗಿ ಓದುತ್ತದೆ", "हर दवा, बोलकर"))
                        .font(.footnote).opacity(0.85)
                }
                Spacer(minLength: 0)
                Image(systemName: "waveform").font(.title2).opacity(0.7)
                    .symbolEffect(.variableColor.iterative, isActive: playing)
            }
            .foregroundStyle(.white)
            .padding(16)
            .frame(maxWidth: .infinity, minHeight: 82)
            .background(LinearGradient(colors: [.green, Theme.brand], startPoint: .leading, endPoint: .trailing),
                        in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .shadow(color: Color.green.opacity(0.3), radius: 14, y: 6)
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel(playing ? "Stop" : "Listen to all medicines")
    }
}

/// Orange box for anything Gemini could not read or that looks wrong. A feature, not an error.
private struct UnclearBox: View {
    let items: [String]
    let voiceLanguage: Language
    @Environment(AppModel.self) private var app

    var body: some View {
        let lang = app.language
        let heading = lang.t("Please check these with your doctor or pharmacist",
                             "ಇವುಗಳನ್ನು ವೈದ್ಯರು ಅಥವಾ ಔಷಧಿ ಅಂಗಡಿಯವರ ಬಳಿ ಖಚಿತಪಡಿಸಿಕೊಳ್ಳಿ",
                             "इन्हें डॉक्टर या दवा दुकान वाले से पक्का करें")
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: "exclamationmark.triangle.fill").font(.title2).foregroundStyle(.orange)
                    .accessibilityHidden(true)
                Text(heading).font(.headline)
                Spacer(minLength: 0)
                SpeakButton(text: items.joined(separator: ". "), id: "unclear", language: voiceLanguage, tint: .orange, diameter: 44)
            }
            ForEach(items, id: \.self) { item in
                Label(item, systemImage: "questionmark.circle.fill")
                    .font(.callout)
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(.primary)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay { RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(Color.orange.opacity(0.45), lineWidth: 1.5) }
    }
}
