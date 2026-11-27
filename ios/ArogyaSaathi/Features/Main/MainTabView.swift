import SwiftUI

struct MainTabView: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        @Bindable var app = app
        let lang = app.language
        TabView(selection: $app.selectedTab) {
            HomeView()
                .tabItem { Label(lang.t("Home", "ಮುಖಪುಟ", "होम"), systemImage: "house.fill") }
                .tag(AppTab.home)
            TodayView()
                .tabItem { Label(lang.t("Today", "ಇಂದು", "आज"), systemImage: "checklist") }
                .tag(AppTab.today)
            HealthView()
                .tabItem { Label(lang.t("Health", "ಆರೋಗ್ಯ", "सेहत"), systemImage: "cross.case.fill") }
                .tag(AppTab.health)
            SettingsView()
                .tabItem { Label(lang.t("Settings", "ಸೆಟ್ಟಿಂಗ್ಸ್", "सेटिंग्स"), systemImage: "gearshape.fill") }
                .tag(AppTab.settings)
        }
        .sensoryFeedback(.selection, trigger: app.selectedTab)
        #if DEBUG
        .task {
            // Rehearsal: `-demoTab today|health|settings` opens that tab.
            switch UserDefaults.standard.string(forKey: "demoTab") {
            case "today": app.selectedTab = .today
            case "health": app.selectedTab = .health
            case "settings": app.selectedTab = .settings
            default: break
            }
        }
        #endif
    }
}
