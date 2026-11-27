import SwiftUI

/// Splash, then first-launch onboarding, then the main tabs.
struct RootView: View {
    @Environment(AppModel.self) private var app
    @State private var showSplash = true

    var body: some View {
        ZStack {
            if showSplash {
                SplashView().transition(.opacity)
            } else if !app.hasOnboarded {
                OnboardingView().transition(.move(edge: .trailing).combined(with: .opacity))
            } else {
                MainTabView().transition(.opacity)
            }
        }
        .task {
            #if DEBUG
            if UserDefaults.standard.bool(forKey: "skipSplash") { showSplash = false; return }
            #endif
            try? await Task.sleep(for: .seconds(2.2))
            withAnimation(.easeInOut(duration: 0.5)) { showSplash = false }
        }
    }
}
