import SwiftUI
import UserNotifications

@main
struct ArogyaSaathiApp: App {
    private let notificationPresenter = NotificationPresenter()

    init() {
        UNUserNotificationCenter.current().delegate = notificationPresenter
        Task { await Reminders.removeFinished() }
        // Self-check: dose times map to the right picture tile.
        assert(DoseSlot.of("08:00") == .morning && DoseSlot.of("13:30") == .afternoon
               && DoseSlot.of("18:00") == .evening && DoseSlot.of("21:00") == .night
               && DoseSlot.of("02:00") == .night && DoseSlot.of("bedtime") == nil)
    }

    var body: some Scene {
        WindowGroup { PrescriptionScreen() }
    }
}
