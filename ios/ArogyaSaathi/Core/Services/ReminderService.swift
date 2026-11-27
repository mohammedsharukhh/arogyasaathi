import UserNotifications
import Foundation

/// Daily dose reminders. Each plays a short Gemini voice clip in the patient's language.
enum ReminderService {
    enum Failure: Error { case denied }

    /// Replaces any earlier reminders with this prescription's. Returns how many were scheduled.
    static func schedule(_ medicines: [Medicine], lang: Language, api: API) async throws -> Int {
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
                if let end { content.userInfo = ["end": end.timeIntervalSince1970] }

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

/// Shows reminders as banners with sound even while the app is open (the demo keeps it open).
final class NotificationPresenter: NSObject, UNUserNotificationCenterDelegate {
    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .sound, .list]
    }
}
