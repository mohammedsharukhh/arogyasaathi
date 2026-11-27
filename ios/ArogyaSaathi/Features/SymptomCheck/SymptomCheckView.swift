import SwiftUI

/// Tap or say what you feel; danger signs show Call 108, the nearest centre, and alert the ASHA worker.
struct SymptomCheckView: View {
    var showsClose = false
    @Environment(AppModel.self) private var app
    @EnvironmentObject private var speaker: Speaker
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var vm = SymptomCheckViewModel()
    @State private var showCentres = false
    @FocusState private var noteFocused: Bool

    var body: some View {
        let lang = app.language
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                if let result = vm.result {
                    resultPanel(result, lang: lang)
                } else {
                    question(lang)
                }
            }
            .padding(20)
            .animation(.smooth, value: vm.result)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle(lang.t("Health check", "ಆರೋಗ್ಯ ಪರೀಕ್ಷೆ", "तबीयत जाँच"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if showsClose {
                ToolbarItem(placement: .cancellationAction) {
                    Button { dismiss() } label: { Image(systemName: "xmark") }.accessibilityLabel("Close")
                }
            }
        }
        .navigationDestination(isPresented: $showCentres) { NearestHealthCentreView() }
        .sensoryFeedback(.warning, trigger: vm.result?.risk == "high")
        .onChange(of: vm.result) { _, r in
            if let r { Task { await speaker.toggle(r.adviceLocal, id: "advice", lang: lang, api: app.api) } }   // speak it right away
        }
        .onDisappear { speaker.stop() }
        #if DEBUG
        // Rehearsal: `-demoSymptomText "..."` runs a check without tapping.
        .task {
            if let t = UserDefaults.standard.string(forKey: "demoSymptomText") { vm.note = t; await vm.check(lang: lang, api: app.api) }
        }
        #endif
    }

    // MARK: Ask

    @ViewBuilder
    private func question(_ lang: Language) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(lang.t("What are you feeling?", "ನಿಮಗೆ ಏನಾಗುತ್ತಿದೆ?", "आपको क्या तकलीफ़ है?")).font(.largeTitle.bold())
            Text(lang.t("Tap what you feel, or type or speak it.", "ನಿಮಗೆ ಆಗುತ್ತಿರುವುದನ್ನು ಒತ್ತಿ, ಅಥವಾ ಬರೆಯಿರಿ/ಹೇಳಿ.", "जो महसूस हो उसे दबाएँ, या लिखें/बोलें।"))
                .font(.subheadline).foregroundStyle(.secondary)
        }

        let columns = Array(repeating: GridItem(.flexible(), spacing: 10), count: typeSize.isAccessibilitySize ? 1 : 3)
        LazyVGrid(columns: columns, spacing: 10) {
            ForEach(Symptom.all) { s in
                let on = vm.picked.contains(s)
                Button { vm.toggle(s) } label: {
                    VStack(spacing: 8) {
                        Image(systemName: s.symbol).font(.title2)
                        Text(s.label(lang)).font(.subheadline.weight(.semibold)).multilineTextAlignment(.center)
                    }
                    .foregroundStyle(on ? .white : (s.danger ? Theme.danger : .primary))
                    .frame(maxWidth: .infinity, minHeight: 96)
                    .padding(.horizontal, 4)
                    .background(on ? AnyShapeStyle((s.danger ? Theme.danger : Theme.brand).gradient)
                                   : AnyShapeStyle(Color(.secondarySystemGroupedBackground)),
                                in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .shadow(color: .black.opacity(0.05), radius: 8, y: 3)
                }
                .buttonStyle(PressableStyle())
                .accessibilityLabel(s.id)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .sensoryFeedback(.selection, trigger: vm.picked)

        @Bindable var vm = vm
        TextField(lang.t("Write here, or tap the keyboard mic and speak",
                         "ಇಲ್ಲಿ ಬರೆಯಿರಿ, ಅಥವಾ ಕೀಬೋರ್ಡ್‌ನ ಮೈಕ್ ಒತ್ತಿ ಮಾತನಾಡಿ",
                         "यहाँ लिखें, या कीबोर्ड का माइक दबाकर बोलें"),
                  text: $vm.note, axis: .vertical)
            .lineLimit(2...5)
            .focused($noteFocused)
            .padding(16)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18, style: .continuous))

        Button {
            noteFocused = false
            Task { await vm.check(lang: lang, api: app.api) }
        } label: {
            HStack(spacing: 16) {
                Group {
                    if vm.isChecking { ProgressView().tint(.white) } else { Image(systemName: "stethoscope").font(.title2) }
                }
                .frame(width: 50, height: 50)
                .background(.white.opacity(0.2), in: .circle)
                VStack(alignment: .leading, spacing: 2) {
                    Text(lang.t("Check now", "ಪರೀಕ್ಷಿಸಿ", "जाँचें")).font(.title3.bold())
                    Text(vm.isChecking ? lang.t("Gemini is checking…", "ಜೆಮಿನಿ ಪರಿಶೀಲಿಸುತ್ತಿದೆ…", "जेमिनी जाँच रहा है…")
                                       : lang.t("Checks for danger signs in a second", "ಒಂದು ಸೆಕೆಂಡಿನಲ್ಲಿ ಅಪಾಯ ಪರೀಕ್ಷೆ", "एक सेकंड में खतरे की जाँच"))
                        .font(.footnote).opacity(0.85)
                }
                Spacer(minLength: 0)
            }
            .foregroundStyle(.white)
            .padding(16)
            .frame(maxWidth: .infinity, minHeight: 82)
            .background(Theme.hero, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .shadow(color: Theme.brand.opacity(0.3), radius: 14, y: 6)
        }
        .buttonStyle(PressableStyle())
        .disabled(vm.text(lang).isEmpty || vm.isChecking)

        Label(lang.t("Not a diagnosis. In danger, call 108 straight away.",
                     "ಇದು ರೋಗನಿರ್ಣಯವಲ್ಲ. ಅಪಾಯವಿದ್ದರೆ ತಕ್ಷಣ 108 ಗೆ ಕರೆ ಮಾಡಿ.",
                     "यह निदान नहीं है। खतरा लगे तो तुरंत 108 पर कॉल करें।"),
              systemImage: "info.circle")
            .font(.footnote)
            .foregroundStyle(.secondary)
    }

    // MARK: Result

    @ViewBuilder
    private func resultPanel(_ r: SymptomCheck, lang: Language) -> some View {
        let style: (color: Color, symbol: String, title: String) = switch r.risk {
        case "high": (Theme.danger, "exclamationmark.triangle.fill", lang.t("Danger sign: get help now", "ತುರ್ತು! ತಕ್ಷಣ ಸಹಾಯ ಪಡೆಯಿರಿ", "खतरा! तुरंत मदद लें"))
        case "medium": (.orange, "figure.walk.motion", lang.t("Needs a check today", "ಇಂದೇ ಪರೀಕ್ಷೆ ಬೇಕು", "आज ही जाँच ज़रूरी"))
        default: (.green, "checkmark.seal.fill", lang.t("No danger signs found", "ಚಿಂತೆ ಬೇಡ", "घबराएँ नहीं"))
        }

        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                Image(systemName: style.symbol).font(.system(size: 40)).accessibilityHidden(true)
                Spacer()
                SpeakButton(text: r.adviceLocal, id: "advice", tint: style.color.opacity(0.8))
                    .overlay { Circle().strokeBorder(.white, lineWidth: 2) }
            }
            Text(style.title).font(.title.bold())
            Text(r.adviceLocal).font(.title3.weight(.medium)).fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(.white)
        .padding(22)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(style.color.gradient, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .shadow(color: style.color.opacity(0.35), radius: 18, y: 8)

        if r.risk == "high" {
            Button { openURL(URL(string: "tel://108")!) } label: {
                BigButtonLabel(title: lang.t("Call 108", "108 ಗೆ ಕರೆ ಮಾಡಿ", "108 पर कॉल करें"), hint: "Call ambulance",
                               symbol: "phone.fill", kind: .filled(Theme.danger))
            }
            .buttonStyle(PressableStyle())
        }
        if r.risk != "low" {
            Button { showCentres = true } label: {
                BigButtonLabel(title: lang.t("Nearest health centre", "ಹತ್ತಿರದ ಆರೋಗ್ಯ ಕೇಂದ್ರ", "पास का स्वास्थ्य केंद्र"),
                               hint: "Map, directions and call", symbol: "cross.case.fill", kind: .filled(.blue))
            }
            .buttonStyle(PressableStyle())
        }

        if r.risk != "low", let ashaURL = app.ashaCallURL {
            Button { openURL(ashaURL) } label: {
                BigButtonLabel(title: lang.t("Call \(app.ashaName.isEmpty ? "your ASHA" : app.ashaName)",
                                             "\(app.ashaName.isEmpty ? "ಆಶಾ ಕಾರ್ಯಕರ್ತೆ" : app.ashaName) ಗೆ ಕರೆ ಮಾಡಿ",
                                             "\(app.ashaName.isEmpty ? "आशा दीदी" : app.ashaName) को कॉल करें"),
                               hint: "Call your ASHA worker", symbol: "person.wave.2.fill", kind: .filled(.green))
            }
            .buttonStyle(PressableStyle())
        }

        if r.alertSent {
            HStack(spacing: 14) {
                Image(systemName: "checkmark.message.fill").font(.title).foregroundStyle(.green)
                VStack(alignment: .leading, spacing: 2) {
                    Text(lang.t("Your ASHA worker has been told", "ಆಶಾ ಕಾರ್ಯಕರ್ತೆಗೆ ಸಂದೇಶ ಹೋಗಿದೆ", "आशा दीदी को खबर भेज दी गई है")).font(.headline)
                    if lang.needsEnglishHint { Text("Alert sent to your ASHA health worker").font(.footnote).foregroundStyle(.secondary) }
                }
            }
            .card()
        }

        Label(source(r), systemImage: "sparkles").font(.footnote).foregroundStyle(.secondary)

        Button { speaker.stop(); vm.reset() } label: {
            Label(lang.t("Check again", "ಮತ್ತೆ ಪರೀಕ್ಷಿಸಿ", "फिर से जाँचें"), systemImage: "arrow.counterclockwise")
                .font(.headline).frame(maxWidth: .infinity, minHeight: 50)
        }
        .buttonStyle(.bordered)
    }

    private func source(_ r: SymptomCheck) -> String {
        switch r.decidedBy {
        case "gemini-decision-1":
            "Gemini Decision 1 · \(Int(r.confidence * 100))% sure · \(String(format: "%.1f", Double(r.latencyMs) / 1000)) s"
        case "keywords": "Safety word list (Gemini unavailable)"
        default: "Offline safety check"
        }
    }
}
