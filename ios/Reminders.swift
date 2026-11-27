//  Dose reminders: a daily local notification for every dose time.
//  Each one plays a short Gemini voice clip in the patient's language, so she hears which medicine to take.

import SwiftUI
import UserNotifications

enum Reminders {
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
                content.title = lang.t("ಔಷಧಿ ಸಮಯ", "दवा का समय") + " · " + med.name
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

    /// Daily reminders repeat forever, so drop the ones whose course has finished. Called at app start.
    static func removeFinished() async {
        let center = UNUserNotificationCenter.current()
        let now = Date.now.timeIntervalSince1970
        let ended = await center.pendingNotificationRequests()
            .filter { ($0.content.userInfo["end"] as? Double).map { $0 < now } ?? false }
            .map(\.identifier)
        center.removePendingNotificationRequests(withIdentifiers: ended)
    }

    /// Fetches one short spoken clip per medicine into Library/Sounds (where iOS looks for notification sounds).
    /// A medicine whose clip fails just uses the default sound.
    private static func voiceClips(for medicines: [Medicine], lang: Language, api: API) async -> [Int: String] {
        let dir = FileManager.default.urls(for: .libraryDirectory, in: .userDomainMask)[0].appendingPathComponent("Sounds")
        try? FileManager.default.removeItem(at: dir)   // old prescription's clips
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)

        return await withTaskGroup(of: (Int, String?).self) { group in
            for (i, med) in medicines.enumerated() {
                let line = lang.t("ಔಷಧಿ ಸಮಯ. \(med.name). \(med.dose). \(med.food(lang).text).",
                                  "दवा का समय। \(med.name)। \(med.dose)। \(med.food(lang).text)।")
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

// MARK: - Card on the result screen

enum ReminderState: Equatable { case idle, working, done(Int), denied, failed }

struct ReminderCard: View {
    let lang: Language
    let state: ReminderState
    let set: () -> Void
    let tryNow: () -> Void
    @Environment(\.openURL) private var openURL

    var body: some View {
        switch state {
        case .idle, .failed:
            Button(action: set) {
                row(symbol: "bell.badge.fill",
                    title: lang.t("ಔಷಧಿ ಸಮಯಕ್ಕೆ ನೆನಪಿಸಿ", "दवा के समय याद दिलाएँ"),
                    subtitle: state == .failed ? "Couldn't set reminders. Tap to try again" : "Set a spoken reminder for every dose")
                    .foregroundStyle(.white)
                    .background(Color.indigo.gradient, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            }
            .buttonStyle(PressableStyle())

        case .working:
            row(symbol: nil,
                title: lang.t("ಧ್ವನಿ ಜ್ಞಾಪನೆಗಳು ಸಿದ್ಧವಾಗುತ್ತಿವೆ…", "आवाज़ वाले रिमाइंडर तैयार हो रहे हैं…"),
                subtitle: "Gemini is recording each reminder")
                .foregroundStyle(.white)
                .background(Color.indigo.gradient, in: RoundedRectangle(cornerRadius: 22, style: .continuous))

        case .done(let count):
            VStack(spacing: 10) {
                row(symbol: "checkmark.circle.fill",
                    title: lang.t("\(count) ಜ್ಞಾಪನೆಗಳು ಸಿದ್ಧ", "\(count) रिमाइंडर लग गए"),
                    subtitle: "\(count) daily reminders, spoken in \(lang.rawValue)")
                    .foregroundStyle(.green)
                    .background(Color.green.opacity(0.12), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                Button(action: tryNow) {
                    Label(lang.t("ಒಂದು ಜ್ಞಾಪನೆ ಕೇಳಿ (10 ಸೆಕೆಂಡ್)", "एक रिमाइंडर सुनें (10 सेकंड)"), systemImage: "bell.and.waves.left.and.right")
                        .font(.headline)
                        .frame(maxWidth: .infinity, minHeight: 52)
                }
                .buttonStyle(.bordered)
                .tint(.indigo)
                .accessibilityHint("Plays a sample reminder in 10 seconds")
            }

        case .denied:
            Button {
                openURL(URL(string: UIApplication.openNotificationSettingsURLString)!)
            } label: {
                row(symbol: "bell.slash.fill",
                    title: lang.t("ಸೂಚನೆಗಳು ಆಫ್ ಆಗಿವೆ", "सूचनाएँ बंद हैं"),
                    subtitle: "Notifications are off. Tap to turn them on in Settings")
                    .foregroundStyle(.orange)
                    .background(Color.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            }
            .buttonStyle(PressableStyle())
        }
    }

    private func row(symbol: String?, title: String, subtitle: String) -> some View {
        HStack(spacing: 16) {
            Group {
                if let symbol { Image(systemName: symbol).font(.title2) } else { ProgressView().tint(.white) }
            }
            .frame(width: 48, height: 48)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.title3.bold())
                Text(subtitle).font(.footnote).opacity(0.85)
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .frame(maxWidth: .infinity, minHeight: 80)
        .accessibilityElement(children: .combine)
    }
}
