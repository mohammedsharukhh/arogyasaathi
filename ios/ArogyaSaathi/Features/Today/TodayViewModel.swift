import Foundation
import Observation

/// Today's doses grouped by time of day, and how many are taken (adherence, an impact metric).
@MainActor @Observable
final class TodayViewModel {
    func sections(_ store: PrescriptionStore) -> [(slot: DoseSlot, doses: [Dose])] {
        let doses = store.doses()
        return DoseSlot.allCases.compactMap { slot in
            let list = doses.filter { $0.slot == slot }
            return list.isEmpty ? nil : (slot, list)
        }
    }

    func progress(_ store: PrescriptionStore) -> (taken: Int, total: Int) {
        let doses = store.doses()
        return (doses.filter(store.isTaken).count, doses.count)
    }

    func toggle(_ dose: Dose, in store: PrescriptionStore) { store.toggle(dose) }
}
