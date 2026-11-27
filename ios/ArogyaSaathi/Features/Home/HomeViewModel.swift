import Foundation
import Observation

@MainActor @Observable
final class HomeViewModel {
    func greeting(_ lang: Language, now: Date = .now) -> String {
        switch Calendar.current.component(.hour, from: now) {
        case 4..<12: lang.t("Good morning", "ಶುಭೋದಯ", "सुप्रभात")
        case 12..<17: lang.t("Good afternoon", "ನಮಸ್ಕಾರ", "नमस्ते")
        default: lang.t("Good evening", "ಶುಭ ಸಂಜೆ", "शुभ संध्या")
        }
    }

    /// Next untaken doses today, or nil when there is nothing (left) for today.
    func nextDoses(_ store: PrescriptionStore) -> (time: String, doses: [Dose])? { store.nextDoses() }

    func allDoneToday(_ store: PrescriptionStore) -> Bool {
        let doses = store.doses()
        return !doses.isEmpty && doses.allSatisfy(store.isTaken)
    }
}
