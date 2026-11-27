import SwiftUI

/// First launch: pick a language (it is spoken aloud), then a short "how it works".
struct OnboardingView: View {
    @Environment(AppModel.self) private var app
    @EnvironmentObject private var speaker: Speaker
    @State private var step = 0
    @State private var picked = false   // nothing pre-selected: a non-reader must choose, not just tap Continue

    var body: some View {
        ZStack {
            LinearGradient(colors: [Theme.brand.opacity(0.18), Color(.systemGroupedBackground)],
                           startPoint: .top, endPoint: .center)
                .ignoresSafeArea()
            if step == 0 { languageStep.transition(.move(edge: .leading).combined(with: .opacity)) }
            else { howItWorksStep.transition(.move(edge: .trailing).combined(with: .opacity)) }
        }
        .animation(.smooth, value: step)
        .onDisappear { speaker.stop() }
    }

    // MARK: Step 1

    private var languageStep: some View {
        VStack(alignment: .leading, spacing: 22) {
            VStack(alignment: .leading, spacing: 8) {
                Image(systemName: "character.bubble.fill")
                    .font(.largeTitle)
                    .foregroundStyle(Theme.brand)
                Text("Choose your language").font(.largeTitle.bold())
                Text("ಭಾಷೆ ಆಯ್ಕೆಮಾಡಿ  ·  अपनी भाषा चुनें").font(.title3).foregroundStyle(.secondary)
            }
            .padding(.top, 40)

            VStack(spacing: 14) {
                ForEach(Language.allCases) { lang in
                    LanguageCard(language: lang, selected: picked && lang == app.language) {
                        app.language = lang
                        picked = true
                        Task { await speaker.toggle(welcome(lang), id: "welcome", lang: lang, api: app.api) }
                    }
                }
            }

            Spacer()

            Button { step = 1 } label: {
                Text(app.language.t("Continue", "ಮುಂದುವರಿಸಿ", "आगे बढ़ें"))
                    .font(.title3.bold())
                    .frame(maxWidth: .infinity, minHeight: 60)
            }
            .buttonStyle(.borderedProminent)
            .tint(Theme.brand)
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .disabled(!picked)
        }
        .padding(24)
        .sensoryFeedback(.selection, trigger: app.language)
        .task {
            // Spoken in all three, so someone who can't read knows what to do.
            try? await Task.sleep(for: .seconds(0.6))
            await speaker.toggle("ನಿಮ್ಮ ಭಾಷೆಯನ್ನು ಆಯ್ಕೆ ಮಾಡಿ. अपनी भाषा चुनें. Please choose your language.",
                                 id: "choose", lang: .kannada, api: app.api)
        }
    }

    private func welcome(_ lang: Language) -> String {
        lang.t("Welcome to ArogyaSaathi. I will explain your medicines in English.",
               "ಆರೋಗ್ಯಸಾಥಿಗೆ ಸ್ವಾಗತ. ನಿಮ್ಮ ಔಷಧಿಗಳನ್ನು ಕನ್ನಡದಲ್ಲಿ ವಿವರಿಸುತ್ತೇನೆ.",
               "आरोग्यसाथी में आपका स्वागत है। मैं आपकी दवाइयाँ हिंदी में समझाऊँगा।")
    }

    // MARK: Step 2

    private var howItWorksStep: some View {
        let lang = app.language
        return VStack(alignment: .leading, spacing: 22) {
            Button { step = 0 } label: { Label(lang.t("Back", "ಹಿಂದೆ", "पीछे"), systemImage: "chevron.left").font(.headline) }
                .padding(.top, 8)

            HStack(alignment: .top) {
                Text(lang.t("How ArogyaSaathi helps", "ಆರೋಗ್ಯಸಾಥಿ ಹೇಗೆ ಸಹಾಯ ಮಾಡುತ್ತದೆ", "आरोग्यसाथी कैसे मदद करता है"))
                    .font(.largeTitle.bold())
                Spacer()
                SpeakButton(text: lang.t(
                    "Take a photo of your prescription. I will read every medicine to you, remind you at every dose, and help you when something is serious.",
                    "ನಿಮ್ಮ ಚೀಟಿಯ ಫೋಟೋ ತೆಗೆಯಿರಿ. ಪ್ರತಿ ಔಷಧಿಯನ್ನು ನಾನು ಓದಿ ಹೇಳುತ್ತೇನೆ, ಪ್ರತಿ ಡೋಸ್‌ಗೆ ನೆನಪಿಸುತ್ತೇನೆ, ಅಪಾಯವಿದ್ದಾಗ ಸಹಾಯ ಮಾಡುತ್ತೇನೆ.",
                    "अपनी पर्ची की फोटो लें। मैं हर दवा पढ़कर सुनाऊँगा, हर खुराक पर याद दिलाऊँगा, और खतरे में मदद करूँगा।"),
                            id: "how", diameter: 52)
            }

            VStack(spacing: 14) {
                FeatureRow(symbol: "doc.text.viewfinder", tint: Theme.brand,
                           title: lang.t("Snap your prescription", "ಚೀಟಿಯ ಫೋಟೋ ತೆಗೆಯಿರಿ", "पर्ची की फोटो लें"),
                           detail: lang.t("Gemini reads even handwritten prescriptions.", "ಕೈಬರಹದ ಚೀಟಿಯನ್ನೂ ಜೆಮಿನಿ ಓದುತ್ತದೆ.", "जेमिनी हाथ से लिखी पर्ची भी पढ़ लेता है।"))
                FeatureRow(symbol: "speaker.wave.2.fill", tint: .green,
                           title: lang.t("Hear every medicine", "ಪ್ರತಿ ಔಷಧಿಯನ್ನು ಕೇಳಿ", "हर दवा सुनें"),
                           detail: lang.t("Simple words, in your language, read aloud.", "ಸರಳ ಪದಗಳಲ್ಲಿ, ನಿಮ್ಮ ಭಾಷೆಯಲ್ಲಿ, ಜೋರಾಗಿ.", "आसान शब्दों में, आपकी भाषा में, बोलकर।"))
                FeatureRow(symbol: "bell.badge.fill", tint: .indigo,
                           title: lang.t("Never miss a dose", "ಡೋಸ್ ತಪ್ಪಿಸಬೇಡಿ", "कोई खुराक न छूटे"),
                           detail: lang.t("Spoken reminders at every dose time.", "ಪ್ರತಿ ಡೋಸ್ ಸಮಯಕ್ಕೆ ಧ್ವನಿ ಜ್ಞಾಪನೆ.", "हर खुराक के समय बोलकर याद दिलाएँ।"))
                FeatureRow(symbol: "cross.case.fill", tint: Theme.danger,
                           title: lang.t("Help when it's serious", "ಅಪಾಯವಿದ್ದಾಗ ಸಹಾಯ", "खतरे में तुरंत मदद"),
                           detail: lang.t("Danger signs alert your ASHA worker and show Call 108.", "ಅಪಾಯದ ಲಕ್ಷಣಗಳಿಗೆ ಆಶಾ ಕಾರ್ಯಕರ್ತೆಗೆ ಸಂದೇಶ, 108 ಕರೆ.", "खतरे के संकेत पर आशा दीदी को खबर और 108 कॉल।"))
            }

            Spacer()

            Text(lang.t("Guidance only, never a diagnosis. Always follow your doctor.",
                        "ಇದು ಮಾಹಿತಿ ಮಾತ್ರ, ರೋಗನಿರ್ಣಯವಲ್ಲ. ವೈದ್ಯರ ಸಲಹೆ ಪಾಲಿಸಿ.",
                        "यह केवल जानकारी है, निदान नहीं। डॉक्टर की सलाह मानें।"))
                .font(.footnote)
                .foregroundStyle(.secondary)

            Button { withAnimation { app.hasOnboarded = true } } label: {
                Text(lang.t("Get started", "ಪ್ರಾರಂಭಿಸಿ", "शुरू करें"))
                    .font(.title3.bold())
                    .frame(maxWidth: .infinity, minHeight: 60)
            }
            .buttonStyle(.borderedProminent)
            .tint(Theme.brand)
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
        .padding(24)
    }
}

private struct LanguageCard: View {
    let language: Language
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 16) {
                Text(language.glyph)
                    .font(.title.bold())
                    .foregroundStyle(selected ? .white : Theme.brand)
                    .frame(width: 60, height: 60)
                    .background(selected ? AnyShapeStyle(Theme.hero) : AnyShapeStyle(Theme.brand.opacity(0.12)), in: .circle)
                VStack(alignment: .leading, spacing: 4) {
                    Text(language.nativeName).font(.title2.bold())
                    Text(language.t("Your medicines, explained", "ನಿಮ್ಮ ಔಷಧಿ, ನಿಮ್ಮ ಭಾಷೆಯಲ್ಲಿ", "आपकी दवा, आपकी भाषा में"))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(.title2)
                    .foregroundStyle(selected ? Theme.brand : Color.secondary.opacity(0.5))
                    .contentTransition(.symbolEffect(.replace))
            }
            .padding(16)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .strokeBorder(selected ? Theme.brand : .clear, lineWidth: 2)
            }
            .shadow(color: .black.opacity(selected ? 0.08 : 0.03), radius: 12, y: 5)
        }
        .buttonStyle(PressableStyle())
        .foregroundStyle(.primary)
        .accessibilityLabel(language.rawValue)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

private struct FeatureRow: View {
    let symbol: String
    let tint: Color
    let title: String
    let detail: String

    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            Image(systemName: symbol)
                .font(.title2)
                .foregroundStyle(.white)
                .frame(width: 52, height: 52)
                .background(tint.gradient, in: RoundedRectangle(cornerRadius: 15, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.headline)
                Text(detail).font(.subheadline).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }
}
