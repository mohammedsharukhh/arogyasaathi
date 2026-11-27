import SwiftUI

/// Full-screen flow for one photo: reading → result (or a friendly failure).
struct ScanFlowView: View {
    @Environment(AppModel.self) private var app
    @EnvironmentObject private var speaker: Speaker
    @Environment(\.dismiss) private var dismiss
    @State private var vm: ScanViewModel

    init(image: UIImage) { _vm = State(initialValue: ScanViewModel(image: image)) }

    var body: some View {
        NavigationStack {
            Group {
                switch vm.phase {
                case .reading:
                    ScrollView { ScanningView(image: vm.image).padding(20) }
                        .background(Color(.systemGroupedBackground))
                case .result(let rx, let lang):
                    PrescriptionResultView(prescription: rx, image: vm.image, explanationLanguage: lang)
                case .failed(let message):
                    ScrollView { failure(message).padding(20) }
                        .background(Color(.systemGroupedBackground))
                }
            }
            .animation(.smooth, value: vm.phaseKey)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { speaker.stop(); dismiss() } label: { Image(systemName: "xmark") }
                        .accessibilityLabel("Close")
                }
                ToolbarItem(placement: .primaryAction) { LanguageMenu() }
            }
        }
        .task { vm.start(language: app.language, api: app.api, store: app.store) }
        .onChange(of: app.language) { _, lang in
            speaker.stop()
            vm.start(language: lang, api: app.api, store: app.store)   // explain the same photo in the new language
        }
        .sensoryFeedback(.success, trigger: vm.successCount)
    }

    private func failure(_ message: String) -> some View {
        let lang = app.language
        return VStack(spacing: 18) {
            Image(systemName: "doc.text.magnifyingglass")
                .font(.system(size: 54))
                .foregroundStyle(.orange)
                .frame(width: 110, height: 110)
                .background(Color.orange.opacity(0.12), in: .circle)
                .padding(.top, 30)
                .accessibilityHidden(true)
            Text(lang.t("We couldn't read it", "ಓದಲು ಆಗಲಿಲ್ಲ", "पढ़ नहीं पाए")).font(.title2.bold())
            Text(lang.t("Check the internet, then try again in good light with the whole prescription in view.",
                        "ಇಂಟರ್ನೆಟ್ ಪರಿಶೀಲಿಸಿ, ಬೆಳಕಿನಲ್ಲಿ ಪೂರ್ತಿ ಚೀಟಿ ಕಾಣುವಂತೆ ಮತ್ತೆ ಫೋಟೋ ತೆಗೆಯಿರಿ.",
                        "इंटरनेट जाँचें, फिर रोशनी में पूरी पर्ची दिखाते हुए दोबारा फोटो लें।"))
                .font(.body).foregroundStyle(.secondary).multilineTextAlignment(.center)
            Text(message.prefix(160)).font(.caption2).foregroundStyle(.tertiary).multilineTextAlignment(.center)
            Button { vm.start(language: app.language, api: app.api, store: app.store) } label: {
                BigButtonLabel(title: lang.t("Try again", "ಮತ್ತೆ ಪ್ರಯತ್ನಿಸಿ", "फिर से कोशिश करें"), hint: "Try again",
                               symbol: "arrow.clockwise")
            }
            .buttonStyle(PressableStyle())
            Button { dismiss() } label: {
                BigButtonLabel(title: lang.t("New photo", "ಹೊಸ ಫೋಟೋ", "नई फोटो"), hint: "New photo",
                               symbol: "camera", kind: .outlined(Theme.brand))
            }
            .buttonStyle(PressableStyle())
        }
    }
}
