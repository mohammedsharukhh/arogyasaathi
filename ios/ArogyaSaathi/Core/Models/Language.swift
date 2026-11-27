import Foundation

/// The patient's language. Drives every label, the voice, and the language Gemini answers in.
enum Language: String, CaseIterable, Identifiable, Codable {
    case english = "English", kannada = "Kannada", hindi = "Hindi"

    var id: String { rawValue }

    /// The language's name in its own script.
    var nativeName: String {
        switch self {
        case .english: "English"
        case .kannada: "ಕನ್ನಡ"
        case .hindi: "हिंदी"
        }
    }

    /// One big letter for language badges.
    var glyph: String {
        switch self {
        case .english: "A"
        case .kannada: "ಕ"
        case .hindi: "हि"
        }
    }

    var voiceCode: String {
        switch self {
        case .english: "en-IN"
        case .kannada: "kn-IN"
        case .hindi: "hi-IN"
        }
    }

    var locale: Locale { Locale(identifier: voiceCode) }

    /// Small English helper text under local-language titles; not needed when the app is in English.
    var needsEnglishHint: Bool { self != .english }

    /// Picks the string for this language.
    func t(_ english: String, _ kannada: String, _ hindi: String) -> String {
        switch self {
        case .english: english
        case .kannada: kannada
        case .hindi: hindi
        }
    }
}
