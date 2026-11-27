import SwiftUI

struct SettingsView: View {
    @Environment(AppModel.self) private var app
    @EnvironmentObject private var speaker: Speaker
    @State private var reminderCount = 0
    @State private var confirmDelete = false

    var body: some View {
        @Bindable var app = app
        let lang = app.language
        NavigationStack {
            Form {
                Section(lang.t("Language", "ಭಾಷೆ", "भाषा")) {
                    Picker(selection: $app.language) {
                        ForEach(Language.allCases) { l in
                            HStack(spacing: 12) {
                                Text(l.glyph).font(.headline).frame(width: 32, height: 32)
                                    .background(Theme.brand.opacity(0.12), in: .circle)
                                VStack(alignment: .leading) {
                                    Text(l.nativeName).font(.headline)
                                    Text(l.rawValue).font(.caption).foregroundStyle(.secondary)
                                }
                            }
                            .tag(l)
                        }
                    } label: { EmptyView() }
                    .pickerStyle(.inline)
                    .labelsHidden()

                    Button {
                        Task { await speaker.toggle(lang.t("Hello! This is how I will read your medicines.",
                                                           "ನಮಸ್ಕಾರ! ನಿಮ್ಮ ಔಷಧಿಗಳನ್ನು ನಾನು ಹೀಗೆ ಓದುತ್ತೇನೆ.",
                                                           "नमस्ते! मैं आपकी दवाइयाँ ऐसे पढ़ूँगा।"),
                                                    id: "voice-test", lang: lang, api: app.api) }
                    } label: {
                        Label(lang.t("Hear the voice", "ಧ್ವನಿಯನ್ನು ಕೇಳಿ", "आवाज़ सुनें"),
                              systemImage: speaker.playingID == "voice-test" ? "speaker.wave.3.fill" : "speaker.wave.2.fill")
                    }
                }

                Section(lang.t("Reminders", "ಜ್ಞಾಪನೆಗಳು", "रिमाइंडर")) {
                    LabeledContent(lang.t("Active daily reminders", "ಸಕ್ರಿಯ ದೈನಂದಿನ ಜ್ಞಾಪನೆಗಳು", "चालू रोज़ के रिमाइंडर"), value: "\(reminderCount)")
                    if reminderCount > 0 {
                        Button(lang.t("Turn off all reminders", "ಎಲ್ಲಾ ಜ್ಞಾಪನೆಗಳನ್ನು ಆಫ್ ಮಾಡಿ", "सारे रिमाइंडर बंद करें"), role: .destructive) {
                            ReminderService.removeAll()
                            reminderCount = 0
                        }
                    }
                }

                Section(lang.t("Your privacy", "ನಿಮ್ಮ ಗೌಪ್ಯತೆ", "आपकी निजता")) {
                    Label(lang.t("Prescription photos are never stored", "ಚೀಟಿಯ ಫೋಟೋಗಳನ್ನು ಉಳಿಸುವುದಿಲ್ಲ", "पर्ची की फोटो कभी सेव नहीं होती"),
                          systemImage: "photo.badge.checkmark")
                    Label(lang.t("Voice answers are deleted right after checking", "ಧ್ವನಿಯನ್ನು ಪರಿಶೀಲನೆಯ ನಂತರ ಅಳಿಸಲಾಗುತ್ತದೆ", "आवाज़ जाँच के तुरंत बाद मिटा दी जाती है"),
                          systemImage: "mic.slash.fill")
                    Label(lang.t("Only danger alerts reach your ASHA worker", "ಅಪಾಯದ ಸಂದೇಶ ಮಾತ್ರ ಆಶಾ ಕಾರ್ಯಕರ್ತೆಗೆ", "सिर्फ़ खतरे की खबर आशा दीदी तक जाती है"),
                          systemImage: "person.badge.shield.checkmark.fill")
                    Button(lang.t("Delete my saved medicines", "ಉಳಿಸಿದ ಔಷಧಿಗಳನ್ನು ಅಳಿಸಿ", "सेव की गई दवाइयाँ मिटाएँ"), role: .destructive) {
                        confirmDelete = true
                    }
                    .disabled(app.store.history.isEmpty)
                }

                Section(lang.t("About", "ಬಗ್ಗೆ", "जानकारी")) {
                    Label("Gemini 4 Neon reads prescriptions", systemImage: "doc.text.viewfinder")
                    Label("Gemini Decision 1 checks danger signs and teach-back", systemImage: "checkmark.shield")
                    Label("Gemini TTS speaks Kannada, Hindi and English", systemImage: "waveform")
                    Label("Cloud Run · Firebase · Apple MapKit", systemImage: "cloud")
                    LabeledContent("Version", value: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0")
                    Text(lang.t("ArogyaSaathi gives guidance only, never a diagnosis. Always follow your doctor. In an emergency call 108.",
                                "ಆರೋಗ್ಯಸಾಥಿ ಮಾಹಿತಿ ಮಾತ್ರ ನೀಡುತ್ತದೆ, ರೋಗನಿರ್ಣಯವಲ್ಲ. ವೈದ್ಯರ ಸಲಹೆ ಪಾಲಿಸಿ. ತುರ್ತು ಸಂದರ್ಭದಲ್ಲಿ 108 ಗೆ ಕರೆ ಮಾಡಿ.",
                                "आरोग्यसाथी सिर्फ़ जानकारी देता है, निदान नहीं। डॉक्टर की सलाह मानें। आपात स्थिति में 108 पर कॉल करें।"))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle(lang.t("Settings", "ಸೆಟ್ಟಿಂಗ್ಸ್", "सेटिंग्स"))
            .task { reminderCount = await ReminderService.activeCount() }
            .confirmationDialog(lang.t("Delete all saved medicines and dose ticks from this phone?",
                                       "ಈ ಫೋನ್‌ನಲ್ಲಿ ಉಳಿಸಿದ ಎಲ್ಲಾ ಔಷಧಿಗಳನ್ನು ಅಳಿಸುವುದೇ?",
                                       "इस फ़ोन से सेव की गई सारी दवाइयाँ मिटाएँ?"),
                                isPresented: $confirmDelete, titleVisibility: .visible) {
                Button(lang.t("Delete", "ಅಳಿಸಿ", "मिटाएँ"), role: .destructive) {
                    app.store.clearAll()
                    ReminderService.removeAll()
                    reminderCount = 0
                }
            }
        }
    }
}
