import UIKit
import Observation

/// "Which medicine is this?": match a photo of a strip/bottle/box to the patient's prescription.
@MainActor @Observable
final class IdentifyMedicineViewModel {
    enum Phase: Equatable { case idle, checking, matched(Int, MedicineMatch), unknown(MedicineMatch), failed }
    private(set) var phase: Phase = .idle
    private(set) var photo: UIImage?

    func identify(_ image: UIImage, medicines: [Medicine], api: API) async {
        photo = image
        phase = .checking
        guard let jpeg = image.resized(maxSide: 1280).jpegData(compressionQuality: 0.7) else { phase = .failed; return }
        do {
            let m = try await api.identifyMedicine(jpeg: jpeg, medicines: medicines)
            phase = medicines.indices.contains(m.index) ? .matched(m.index, m) : .unknown(m)
        } catch {
            phase = .failed
        }
    }

    func reset() {
        phase = .idle
        photo = nil
    }

    /// What we say aloud: "This is your blue medicine, Amoxicillin: morning, night, after food."
    static func spoken(_ index: Int, medicines: [Medicine], lang: Language) -> String {
        let med = medicines[index]
        let colour = Theme.medicineColorName(index, lang)
        return lang.t("This is your \(colour) medicine. ", "ಇದು ನಿಮ್ಮ \(colour) ಬಣ್ಣದ ಔಷಧಿ. ", "यह आपकी \(colour) रंग वाली दवा है। ")
            + med.spokenSchedule(lang)
    }

    static func notFound(_ lang: Language) -> String {
        lang.t("I can't match this to your prescription. Please ask your pharmacist before taking it.",
               "ಇದು ನಿಮ್ಮ ಚೀಟಿಯಲ್ಲಿರುವ ಔಷಧಿ ಎಂದು ಖಚಿತವಿಲ್ಲ. ತೆಗೆದುಕೊಳ್ಳುವ ಮೊದಲು ಔಷಧಿ ಅಂಗಡಿಯವರನ್ನು ಕೇಳಿ.",
               "यह आपकी पर्ची की दवा से मेल नहीं खाती। लेने से पहले दवा दुकान वाले से पूछें।")
    }
}
