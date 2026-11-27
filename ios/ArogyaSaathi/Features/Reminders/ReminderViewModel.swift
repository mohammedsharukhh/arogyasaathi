import Foundation
import Observation

@MainActor @Observable
final class ReminderViewModel {
    enum State: Equatable { case idle, working, done(Int), denied, failed }
    private(set) var state: State = .idle

    func schedule(_ medicines: [Medicine], prescriptionID: UUID?, lang: Language, api: API) async {
        state = .working
        do {
            state = .done(try await ReminderService.schedule(medicines, prescriptionID: prescriptionID, lang: lang, api: api))
        } catch ReminderService.Failure.denied {
            state = .denied
        } catch {
            state = .failed
        }
    }

    func tryOneNow() async { await ReminderService.tryOneNow() }
}
