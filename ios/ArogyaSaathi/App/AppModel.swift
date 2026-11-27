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

    // Kept on this phone only.
    var ashaName: String { didSet { UserDefaults.standard.set(ashaName, forKey: "ashaName") } }
    var ashaPhone: String { didSet { UserDefaults.standard.set(ashaPhone, forKey: "ashaPhone") } }
    var familyName: String { didSet { UserDefaults.standard.set(familyName, forKey: "familyName") } }
    var familyPhone: String { didSet { UserDefaults.standard.set(familyPhone, forKey: "familyPhone") } }
    var largeText: Bool { didSet { UserDefaults.standard.set(largeText, forKey: "largeText") } }

    var ashaCallURL: URL? { Self.telURL(ashaPhone) }

    static func telURL(_ phone: String) -> URL? {
        let digits = phone.filter { $0.isNumber || $0 == "+" }
        return digits.count >= 6 ? URL(string: "tel://" + digits) : nil
    }

    /// WhatsApp needs the country code; Indian 10-digit numbers get 91.
    static func whatsAppURL(_ phone: String, text: String) -> URL? {
        var digits = phone.filter(\.isNumber)
        if digits.count == 10 { digits = "91" + digits }
        guard digits.count >= 11, let q = text.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) else { return nil }
        return URL(string: "https://wa.me/\(digits)?text=\(q)")
    }

    let api = API()
    let store = PrescriptionStore()

    init() {
        language = Language(rawValue: UserDefaults.standard.string(forKey: "language") ?? "") ?? .english
        hasOnboarded = UserDefaults.standard.bool(forKey: "onboarded")
        let d = UserDefaults.standard
        ashaName = d.string(forKey: "ashaName") ?? ""
        ashaPhone = d.string(forKey: "ashaPhone") ?? ""
        familyName = d.string(forKey: "familyName") ?? ""
        familyPhone = d.string(forKey: "familyPhone") ?? ""
        largeText = d.bool(forKey: "largeText")
    }
}
