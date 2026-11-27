import SwiftUI
import UserNotifications

@main
struct ArogyaSaathiApp: App {
    @State private var app: AppModel
    @StateObject private var speaker = Speaker()
    private let notificationPresenter = NotificationPresenter()

    init() {
        let model = AppModel()
        _app = State(initialValue: model)
        notificationPresenter.onTaken = { index, time, rx in
            model.store.markTaken(medicineIndex: index, time: time, prescriptionID: rx)
        }
        notificationPresenter.onOpen = { model.selectedTab = .today }
        UNUserNotificationCenter.current().delegate = notificationPresenter
        Task { await ReminderService.removeFinished() }
        Self.selfCheck()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(app)
                .environmentObject(speaker)
                .tint(Theme.brand)
                .fontDesign(.rounded)
        }
    }

    /// Cheap checks of the dose logic every debug launch.
    private static func selfCheck() {
        assert(DoseSlot.of("08:00") == .morning && DoseSlot.of("13:30") == .afternoon
               && DoseSlot.of("18:00") == .evening && DoseSlot.of("21:00") == .night
               && DoseSlot.of("02:00") == .night && DoseSlot.of("bedtime") == nil)
        let med = Medicine(name: "Test", purpose: "", dose: "", times: ["08:00"], withFood: "any",
                           durationDays: 5, explanationLocal: "")
        let start = Date.now
        assert(med.isActive(on: start, since: start)
               && med.isActive(on: start.addingTimeInterval(4 * 86_400), since: start)
               && !med.isActive(on: start.addingTimeInterval(5 * 86_400), since: start))
    }
}
