import UserNotifications
import Foundation

/// Daily dose reminders. Each plays a short Gemini voice clip in the patient's language.
enum ReminderService {
    enum Failure: Error { case denied }

    /// Replaces any earlier reminders with this prescription's. Returns how many were scheduled.
    static let category = "DOSE"

    /// "Taken ✓" and "In 10 min" buttons on every dose reminder, in the patient's language.
    static func registerActions(_ lang: Language) {
        let taken = UNNotificationAction(identifier: "TAKEN", title: lang.t("Taken ✓", "ತೆಗೆದುಕೊಂಡೆ ✓", "ले ली ✓"))
        let snooze = UNNotificationAction(identifier: "SNOOZE", title: lang.t("In 10 min", "10 ನಿಮಿಷದಲ್ಲಿ", "10 मिनट में"))
        UNUserNotificationCenter.current().setNotificationCategories([
            UNNotificationCategory(identifier: category, actions: [taken, snooze], intentIdentifiers: [])])
    }

    static func schedule(_ medicines: [Medicine], prescriptionID: UUID?, lang: Language, api: API) async throws -> Int {
        let center = UNUserNotificationCenter.current()
        guard try await center.requestAuthorization(options: [.alert, .sound, .badge]) else { throw Failure.denied }
        center.removeAllPendingNotificationRequests()   // one prescription at a time
        let voices = await voiceClips(for: medicines, lang: lang, api: api)

        var count = 0
        for (i, med) in medicines.enumerated() {
            let end = med.durationDays.flatMap { Calendar.current.date(byAdding: .day, value: $0, to: .now) }
            for time in med.times {
                let parts = time.split(separator: ":").compactMap { Int($0) }
                guard parts.count == 2 else { continue }   // "as needed" etc. stay on the card only

                let content = UNMutableNotificationContent()
                content.title = lang.t("Medicine time", "ಔಷಧಿ ಸಮಯ", "दवा का समय") + " · " + med.name
                content.body = "\(med.dose) · \(med.food(lang).text)"
                content.sound = voices[i].map { UNNotificationSound(named: UNNotificationSoundName($0)) } ?? .default
                content.categoryIdentifier = category
                var info: [String: Any] = ["index": i, "time": time]
                if let prescriptionID { info["rx"] = prescriptionID.uuidString }
                if let end { info["end"] = end.timeIntervalSince1970 }
                content.userInfo = info

                let trigger = UNCalendarNotificationTrigger(dateMatching: DateComponents(hour: parts[0], minute: parts[1]),
                                                            repeats: true)
                try await center.add(UNNotificationRequest(identifier: "dose-\(i)-\(time)", content: content, trigger: trigger))
                count += 1
            }
        }
        return count
    }

    /// Demo and reassurance: plays the first reminder 10 seconds from now.
    static func tryOneNow() async {
        let center = UNUserNotificationCenter.current()
        guard let first = await center.pendingNotificationRequests()
            .filter({ $0.identifier.hasPrefix("dose-") }).min(by: { $0.identifier < $1.identifier }) else { return }
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 10, repeats: false)
        try? await center.add(UNNotificationRequest(identifier: "try-now", content: first.content, trigger: trigger))
    }

    static func activeCount() async -> Int {
        await UNUserNotificationCenter.current().pendingNotificationRequests().filter { $0.identifier.hasPrefix("dose-") }.count
    }

    static func removeAll() {
        UNUserNotificationCenter.current().removeAllPendingNotificationRequests()
    }

    /// Daily reminders repeat forever, so drop the ones whose course has finished. Called at app start.
    static func removeFinished() async {
        let center = UNUserNotificationCenter.current()
        let now = Date.now.timeIntervalSince1970
        let ended = await center.pendingNotificationRequests()
            .filter { ($0.content.userInfo["end"] as? Double).map { $0 < now } ?? false }
            .map(\.identifier)
        center.removePendingNotificationRequests(withIdentifiers: ended)
    }

    /// One short spoken clip per medicine in Library/Sounds (where iOS looks for notification sounds).
    /// A medicine whose clip fails just uses the default sound.
    private static func voiceClips(for medicines: [Medicine], lang: Language, api: API) async -> [Int: String] {
        let dir = FileManager.default.urls(for: .libraryDirectory, in: .userDomainMask)[0].appendingPathComponent("Sounds")
        try? FileManager.default.removeItem(at: dir)   // old prescription's clips
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)

        return await withTaskGroup(of: (Int, String?).self) { group in
            for (i, med) in medicines.enumerated() {
                let food = med.food(lang).text
                let line = lang.t("Medicine time. \(med.name). \(med.dose). \(food).",
                                  "ಔಷಧಿ ಸಮಯ. \(med.name). \(med.dose). \(food).",
                                  "दवा का समय। \(med.name)। \(med.dose)। \(food)।")
                group.addTask {
                    guard let wav = try? await api.speak(line, lang: lang) else { return (i, nil) }
                    let name = "dose-\(i)-\(UUID().uuidString.prefix(6)).wav"   // new name so iOS doesn't reuse a cached sound
                    return (i, (try? wav.write(to: dir.appendingPathComponent(name))) != nil ? name : nil)
                }
            }
            var clips: [Int: String] = [:]
            for await (i, name) in group { clips[i] = name }
            return clips
        }
    }
}

/// Shows reminders even while the app is open, and handles their buttons:
/// "Taken ✓" ticks the dose, "In 10 min" reminds again, tapping the reminder opens Today.
final class NotificationPresenter: NSObject, UNUserNotificationCenterDelegate {
    var onTaken: (@MainActor (_ medicineIndex: Int, _ time: String, _ prescriptionID: String) -> Void)?
    var onOpen: (@MainActor () -> Void)?

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .sound, .list]
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        let content = response.notification.request.content
        switch response.actionIdentifier {
        case "TAKEN":
            if let i = content.userInfo["index"] as? Int, let time = content.userInfo["time"] as? String,
               let rx = content.userInfo["rx"] as? String {
                await onTaken?(i, time, rx)
            }
        case "SNOOZE":
            let again = UNNotificationRequest(identifier: "snooze-\(UUID().uuidString)", content: content,
                                              trigger: UNTimeIntervalNotificationTrigger(timeInterval: 600, repeats: false))
            try? await center.add(again)
        default:
            await onOpen?()
        }
    }
}
