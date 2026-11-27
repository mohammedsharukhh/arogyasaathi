import Foundation
import Observation

enum AppTab: Hashable { case home, today, health, settings }

/// App-wide state shared by every screen: language, onboarding, the backend client and saved medicines.
@MainActor @Observable
final class AppModel {
    var language: Language {
        didSet { UserDefaults.standard.set(language.rawValue, forKey: "language") }
    }
    var hasOnboarded: Bool {
        didSet { UserDefaults.standard.set(hasOnboarded, forKey: "onboarded") }
    }
    var selectedTab: AppTab = .home

    let api = API()
    let store = PrescriptionStore()

    init() {
        language = Language(rawValue: UserDefaults.standard.string(forKey: "language") ?? "") ?? .english
        hasOnboarded = UserDefaults.standard.bool(forKey: "onboarded")
    }
}
