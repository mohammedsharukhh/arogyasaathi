import SwiftUI

/// Brand colours and shared surfaces. Calm medical teal with a warm saffron accent.
enum Theme {
    static let brand = Color(red: 0.03, green: 0.50, blue: 0.44)
    static let brandDeep = Color(red: 0.01, green: 0.29, blue: 0.30)
    static let saffron = Color(red: 0.98, green: 0.58, blue: 0.13)
    static let danger = Color(red: 0.86, green: 0.16, blue: 0.20)

    static let hero = LinearGradient(colors: [brand, brandDeep], startPoint: .topLeading, endPoint: .bottomTrailing)
    static let dangerGradient = LinearGradient(colors: [Color(red: 0.95, green: 0.27, blue: 0.27), danger],
                                               startPoint: .topLeading, endPoint: .bottomTrailing)

    /// One colour per medicine, so a patient can say "the blue one" without reading.
    static let medicinePalette: [Color] = [.blue, .purple, .pink, .indigo, .teal, .orange, .brown]
    static func medicineColor(_ index: Int) -> Color { medicinePalette[index % medicinePalette.count] }

    /// Spoken colour name, so the patient hears "your blue medicine".
    static func medicineColorName(_ index: Int, _ lang: Language) -> String {
        let names: [(String, String, String)] = [("blue", "ನೀಲಿ", "नीली"), ("purple", "ನೇರಳೆ", "बैंगनी"), ("pink", "ಗುಲಾಬಿ", "गुलाबी"),
                                                 ("dark blue", "ಕಡು ನೀಲಿ", "गहरी नीली"), ("teal", "ಹಸಿರು-ನೀಲಿ", "हरी-नीली"),
                                                 ("orange", "ಕಿತ್ತಳೆ", "नारंगी"), ("brown", "ಕಂದು", "भूरी")]
        let n = names[index % names.count]
        return lang.t(n.0, n.1, n.2)
    }

    static let corner: CGFloat = 24
}

extension View {
    /// Standard raised card on the grouped background.
    func card(padding: CGFloat = 18, corner: CGFloat = Theme.corner) -> some View {
        self.padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: corner, style: .continuous))
            .shadow(color: .black.opacity(0.06), radius: 14, y: 6)
    }
}
