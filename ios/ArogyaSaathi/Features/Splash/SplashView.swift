import SwiftUI

/// Branded launch: logo pops in, a pulse ring spreads, name and tagline fade up.
struct SplashView: View {
    @State private var appear = false
    @State private var pulse = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            Theme.hero.ignoresSafeArea()
            // Soft light in the corners.
            Circle().fill(.white.opacity(0.07)).frame(width: 420).offset(x: 170, y: -330)
            Circle().fill(Theme.saffron.opacity(0.12)).frame(width: 320).offset(x: -170, y: 360)

            VStack(spacing: 26) {
                ZStack {
                    Circle()
                        .stroke(.white.opacity(0.35), lineWidth: 2)
                        .frame(width: 150, height: 150)
                        .scaleEffect(pulse ? 1.6 : 1)
                        .opacity(pulse ? 0 : 1)
                    RoundedRectangle(cornerRadius: 36, style: .continuous)
                        .fill(.white)
                        .frame(width: 128, height: 128)
                        .shadow(color: .black.opacity(0.25), radius: 24, y: 12)
                    Image(systemName: "heart.text.square.fill")
                        .font(.system(size: 62, weight: .semibold))
                        .foregroundStyle(Theme.hero)
                    Image(systemName: "waveform")
                        .font(.system(size: 22, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 44, height: 44)
                        .background(Theme.saffron.gradient, in: .circle)
                        .offset(x: 52, y: 52)
                }
                .scaleEffect(appear ? 1 : 0.6)
                .opacity(appear ? 1 : 0)

                VStack(spacing: 10) {
                    Text("ArogyaSaathi")
                        .font(.system(size: 40, weight: .heavy, design: .rounded))
                    Text("Your medicines, explained in your language")
                        .font(.headline)
                        .opacity(0.9)
                    Text("ನಿಮ್ಮ ಔಷಧಿ, ನಿಮ್ಮ ಭಾಷೆಯಲ್ಲಿ  ·  आपकी दवा, आपकी भाषा में")
                        .font(.subheadline)
                        .opacity(0.75)
                }
                .multilineTextAlignment(.center)
                .foregroundStyle(.white)
                .offset(y: appear ? 0 : 16)
                .opacity(appear ? 1 : 0)
            }
            .padding(.horizontal, 24)

            VStack {
                Spacer()
                Label("Powered by Gemini 4", systemImage: "sparkles")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.8))
                    .padding(.bottom, 24)
                    .opacity(appear ? 1 : 0)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("ArogyaSaathi. Your medicines, explained in your language.")
        .onAppear {
            withAnimation(reduceMotion ? .none : .spring(response: 0.7, dampingFraction: 0.7)) { appear = true }
            guard !reduceMotion else { return }
            withAnimation(.easeOut(duration: 1.4).repeatForever(autoreverses: false).delay(0.4)) { pulse = true }
        }
    }
}
