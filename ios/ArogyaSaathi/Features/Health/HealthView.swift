import SwiftUI

/// Health tab: emergency first, then the symptom check, nearest centres and a danger-signs guide.
struct HealthView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.openURL) private var openURL

    private enum Route: Hashable { case symptoms, centres }

    var body: some View {
        let lang = app.language
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    emergencyCard(lang)

                    NavigationLink(value: Route.symptoms) {
                        BigButtonLabel(title: lang.t("Feeling unwell?", "ಆರೋಗ್ಯ ತೊಂದರೆ ಇದೆಯೇ?", "तबीयत ठीक नहीं है?"),
                                       hint: "Check danger signs with Gemini", symbol: "stethoscope", kind: .outlined(Theme.danger))
                    }
                    .buttonStyle(PressableStyle())

                    NavigationLink(value: Route.centres) {
                        BigButtonLabel(title: lang.t("Nearest health centre", "ಹತ್ತಿರದ ಆರೋಗ್ಯ ಕೇಂದ್ರ", "पास का स्वास्थ्य केंद्र"),
                                       hint: "Map, directions and call", symbol: "map.fill", kind: .outlined(.blue))
                    }
                    .buttonStyle(PressableStyle())

                    SectionHeader(title: lang.t("Danger signs", "ಅಪಾಯದ ಲಕ್ಷಣಗಳು", "खतरे के संकेत"), symbol: "exclamationmark.triangle.fill")
                    dangerSigns(lang)
                }
                .padding(20)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle(lang.t("Health", "ಆರೋಗ್ಯ", "सेहत"))
            .navigationDestination(for: Route.self) { route in
                switch route {
                case .symptoms: SymptomCheckView()
                case .centres: NearestHealthCentreView()
                }
            }
        }
    }

    private func emergencyCard(_ lang: Language) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Image(systemName: "light.beacon.max.fill").font(.title)
                Spacer()
                Text("108").font(.system(size: 34, weight: .heavy, design: .rounded))
            }
            Text(lang.t("Emergency?", "ತುರ್ತು ಪರಿಸ್ಥಿತಿಯೇ?", "आपातकाल?")).font(.title.bold())
            Text(lang.t("Chest pain, trouble breathing, heavy bleeding or fainting: call now. It's free.",
                        "ಎದೆ ನೋವು, ಉಸಿರಾಟದ ತೊಂದರೆ, ಹೆಚ್ಚು ರಕ್ತಸ್ರಾವ ಅಥವಾ ಮೂರ್ಛೆ: ಈಗಲೇ ಕರೆ ಮಾಡಿ. ಉಚಿತ.",
                        "सीने में दर्द, सांस की तकलीफ़, ज़्यादा खून या बेहोशी: अभी कॉल करें। मुफ़्त है।"))
                .font(.callout).opacity(0.92)
            Button { openURL(URL(string: "tel://108")!) } label: {
                Label(lang.t("Call 108 now", "ಈಗ 108 ಗೆ ಕರೆ ಮಾಡಿ", "अभी 108 पर कॉल करें"), systemImage: "phone.fill")
                    .font(.title3.bold())
                    .foregroundStyle(Theme.danger)
                    .frame(maxWidth: .infinity, minHeight: 56)
                    .background(.white, in: Capsule())
            }
            .buttonStyle(PressableStyle())
        }
        .foregroundStyle(.white)
        .padding(22)
        .background(Theme.dangerGradient, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .shadow(color: Theme.danger.opacity(0.35), radius: 18, y: 8)
    }

    private func dangerSigns(_ lang: Language) -> some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
            ForEach(Symptom.all.filter(\.danger)) { s in
                HStack(spacing: 10) {
                    Image(systemName: s.symbol).font(.title3).foregroundStyle(Theme.danger)
                        .frame(width: 40, height: 40)
                        .background(Theme.danger.opacity(0.1), in: Circle())
                    Text(s.label(lang)).font(.subheadline.weight(.semibold)).fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }
                .padding(12)
                .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            }
        }
    }
}
