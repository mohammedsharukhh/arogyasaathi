import SwiftUI

/// While Gemini reads: the photo with a scanning sweep and rotating status lines.
struct ScanningView: View {
    let image: UIImage
    @Environment(AppModel.self) private var app
    @State private var sweep = false
    @State private var step = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var steps: [(String, String)] {
        let lang = app.language
        return [
            ("text.viewfinder", lang.t("Reading the handwriting…", "ಕೈಬರಹ ಓದುತ್ತಿದ್ದೇವೆ…", "लिखावट पढ़ रहे हैं…")),
            ("pills.fill", lang.t("Finding each medicine…", "ಔಷಧಿಗಳನ್ನು ಹುಡುಕುತ್ತಿದ್ದೇವೆ…", "दवाइयाँ ढूँढ रहे हैं…")),
            ("checkmark.shield.fill", lang.t("Checking for anything unusual…", "ಅಸಾಮಾನ್ಯವಾದುದನ್ನು ಪರಿಶೀಲಿಸುತ್ತಿದ್ದೇವೆ…", "कुछ असामान्य तो नहीं, जाँच रहे हैं…")),
            ("text.bubble.fill", lang.t("Writing it in simple words…", "ಸರಳ ಪದಗಳಲ್ಲಿ ಬರೆಯುತ್ತಿದ್ದೇವೆ…", "आसान शब्दों में लिख रहे हैं…")),
        ]
    }

    var body: some View {
        VStack(spacing: 22) {
            Image(uiImage: image)
                .resizable()
                .scaledToFit()
                .frame(maxHeight: 380)
                .overlay {
                    GeometryReader { geo in
                        LinearGradient(colors: [.clear, Theme.brand.opacity(0.55), .clear], startPoint: .top, endPoint: .bottom)
                            .frame(height: 90)
                            .offset(y: sweep ? geo.size.height - 90 : 0)
                    }
                    .opacity(reduceMotion ? 0 : 1)
                }
                .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                .overlay { RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(Theme.brand.opacity(0.4), lineWidth: 2) }
                .shadow(color: .black.opacity(0.15), radius: 18, y: 8)
                .accessibilityHidden(true)
                .onAppear {
                    guard !reduceMotion else { return }
                    withAnimation(.easeInOut(duration: 1.6).repeatForever(autoreverses: true)) { sweep = true }
                }

            VStack(alignment: .leading, spacing: 14) {
                ForEach(Array(steps.enumerated()), id: \.offset) { i, s in
                    HStack(spacing: 14) {
                        Group {
                            if i < step { Image(systemName: "checkmark.circle.fill").foregroundStyle(.green) }
                            else if i == step { ProgressView() }
                            else { Image(systemName: s.0).foregroundStyle(.tertiary) }
                        }
                        .font(.title3)
                        .frame(width: 30)
                        Text(s.1)
                            .font(i == step ? .headline : .subheadline)
                            .foregroundStyle(i <= step ? .primary : .secondary)
                    }
                }
                Label("Gemini 4 Neon", systemImage: "sparkles")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Theme.brand)
                    .padding(.top, 4)
            }
            .card()
            .accessibilityElement(children: .combine)
        }
        .task {
            while !Task.isCancelled && step < steps.count - 1 {
                try? await Task.sleep(for: .seconds(3.5))
                withAnimation(.smooth) { step += 1 }
            }
        }
    }
}
