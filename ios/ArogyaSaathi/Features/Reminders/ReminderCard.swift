import SwiftUI

/// "Remind me at every dose": spoken reminders in the patient's language, plus a 10-second sample.
struct ReminderCard: View {
    let medicines: [Medicine]
    @Environment(AppModel.self) private var app
    @Environment(\.openURL) private var openURL
    @State private var vm = ReminderViewModel()

    var body: some View {
        let lang = app.language
        if medicines.contains(where: { !$0.times.isEmpty }) {
            switch vm.state {
            case .idle, .failed:
                Button { Task { await vm.schedule(medicines, prescriptionID: app.store.current?.id, lang: lang, api: app.api) } } label: {
                    BigButtonLabel(title: lang.t("Remind me at every dose", "ಪ್ರತಿ ಡೋಸ್‌ಗೆ ನೆನಪಿಸಿ", "हर खुराक पर याद दिलाएँ"),
                                   hint: vm.state == .failed ? "Couldn't set reminders. Tap to try again" : "Spoken reminders for every dose",
                                   symbol: "bell.badge.fill", kind: .filled(.indigo))
                }
                .buttonStyle(PressableStyle())

            case .working:
                HStack(spacing: 16) {
                    ProgressView().tint(.white).frame(width: 50, height: 50)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(lang.t("Recording your reminders…", "ಧ್ವನಿ ಜ್ಞಾಪನೆಗಳು ಸಿದ್ಧವಾಗುತ್ತಿವೆ…", "आवाज़ वाले रिमाइंडर तैयार हो रहे हैं…"))
                            .font(.title3.bold())
                        Text("Gemini is recording each reminder").font(.footnote).opacity(0.85)
                    }
                    Spacer(minLength: 0)
                }
                .foregroundStyle(.white)
                .padding(16)
                .frame(maxWidth: .infinity, minHeight: 82)
                .background(Color.indigo.gradient, in: RoundedRectangle(cornerRadius: 22, style: .continuous))

            case .done(let count):
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 14) {
                        Image(systemName: "checkmark.circle.fill").font(.title).foregroundStyle(.green)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(lang.t("\(count) reminders set", "\(count) ಜ್ಞಾಪನೆಗಳು ಸಿದ್ಧ", "\(count) रिमाइंडर लग गए")).font(.title3.bold())
                            Text(lang.t("Every day, spoken in \(lang.nativeName)", "ಪ್ರತಿದಿನ, \(lang.nativeName)ದಲ್ಲಿ ಧ್ವನಿಯೊಂದಿಗೆ", "हर दिन, \(lang.nativeName) में बोलकर"))
                                .font(.footnote).foregroundStyle(.secondary)
                        }
                    }
                    Button { Task { await vm.tryOneNow() } } label: {
                        Label(lang.t("Hear one in 10 seconds", "10 ಸೆಕೆಂಡಿನಲ್ಲಿ ಒಂದನ್ನು ಕೇಳಿ", "10 सेकंड में एक सुनें"),
                              systemImage: "bell.and.waves.left.and.right")
                            .font(.headline)
                            .frame(maxWidth: .infinity, minHeight: 50)
                    }
                    .buttonStyle(.bordered)
                    .tint(.indigo)
                    .accessibilityHint("Plays a sample reminder in 10 seconds")
                }
                .card()

            case .denied:
                Button { openURL(URL(string: UIApplication.openNotificationSettingsURLString)!) } label: {
                    BigButtonLabel(title: lang.t("Notifications are off", "ಸೂಚನೆಗಳು ಆಫ್ ಆಗಿವೆ", "सूचनाएँ बंद हैं"),
                                   hint: "Tap to turn them on in Settings", symbol: "bell.slash.fill", kind: .tinted(.orange))
                }
                .buttonStyle(PressableStyle())
            }
        }
    }
}
