//  Red-flag check: tap or say what you feel. Gemini Decision 1 scores it in about a second;
//  danger signs show Call 108 and the nearest health centre, and the ASHA worker gets an alert.

import SwiftUI

private struct Symptom: Identifiable, Hashable {
    let id: String          // English, sent with the local words so the model and word list both see it
    let kannada: String
    let hindi: String
    let symbol: String
    let danger: Bool        // offline safety net: these alone mean "high"

    func label(_ lang: Language) -> String { lang.t(kannada, hindi) }

    static let all: [Symptom] = [
        Symptom(id: "chest pain", kannada: "ಎದೆ ನೋವು", hindi: "सीने में दर्द", symbol: "heart.fill", danger: true),
        Symptom(id: "breathing trouble", kannada: "ಉಸಿರಾಟದ ತೊಂದರೆ", hindi: "सांस लेने में तकलीफ़", symbol: "lungs.fill", danger: true),
        Symptom(id: "heavy bleeding", kannada: "ರಕ್ತಸ್ರಾವ", hindi: "खून बहना", symbol: "drop.fill", danger: true),
        Symptom(id: "fainting", kannada: "ಮೂರ್ಛೆ", hindi: "बेहोशी", symbol: "figure.fall", danger: true),
        Symptom(id: "fits", kannada: "ಸೆಳೆತ", hindi: "दौरा", symbol: "bolt.heart.fill", danger: true),
        Symptom(id: "very high fever", kannada: "ತುಂಬಾ ಜ್ವರ", hindi: "तेज़ बुखार", symbol: "thermometer.high", danger: true),
        Symptom(id: "headache", kannada: "ತಲೆನೋವು", hindi: "सिरदर्द", symbol: "brain.head.profile", danger: false),
        Symptom(id: "cough", kannada: "ಕೆಮ್ಮು", hindi: "खांसी", symbol: "wind", danger: false),
        Symptom(id: "tiredness", kannada: "ಸುಸ್ತು", hindi: "कमज़ोरी", symbol: "bed.double.fill", danger: false),
    ]
}

struct SymptomCheckView: View {
    let lang: Language
    let api: API

    @StateObject private var speaker = Speaker()
    @State private var picked: Set<Symptom> = []
    @State private var note = ""
    @State private var isChecking = false
    @State private var result: SymptomCheck?
    @State private var showHealthCentres = false
    @FocusState private var noteFocused: Bool
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(\.dynamicTypeSize) private var typeSize

    private var text: String {
        (picked.sorted { $0.id < $1.id }.map { "\($0.label(lang)) (\($0.id))" } + [note])
            .filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
            .joined(separator: ", ")
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    if let result {
                        ResultPanel(result: result, lang: lang, speaker: speaker, api: api,
                                    call108: { openURL(URL(string: "tel://108")!) },
                                    showCentres: { showHealthCentres = true })
                    } else {
                        question
                    }
                }
                .padding(20)
                .animation(.smooth, value: result?.risk)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle(lang.t("ಆರೋಗ್ಯ ಪರೀಕ್ಷೆ", "तबीयत जाँच"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { dismiss() } label: { Image(systemName: "xmark") }.accessibilityLabel("Close")
                }
            }
            .sheet(isPresented: $showHealthCentres) { NearestHealthCentreView() }
            .sensoryFeedback(.warning, trigger: result?.risk == "high")
            .onDisappear { speaker.stop() }
            #if DEBUG
            // Rehearsal: launch with `-demoSymptoms YES -demoSymptomText "..."` to run a check without tapping.
            .task {
                if let t = UserDefaults.standard.string(forKey: "demoSymptomText") { note = t; await check() }
            }
            #endif
        }
    }

    // MARK: Ask

    @ViewBuilder
    private var question: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(lang.t("ನಿಮಗೆ ಏನಾಗುತ್ತಿದೆ?", "आपको क्या तकलीफ़ है?")).font(.title.bold())
            Text("Tap what you feel, or type or speak it").font(.subheadline).foregroundStyle(.secondary)
        }

        let columns = Array(repeating: GridItem(.flexible(), spacing: 10), count: typeSize.isAccessibilitySize ? 1 : 3)
        LazyVGrid(columns: columns, spacing: 10) {
            ForEach(Symptom.all) { s in
                let on = picked.contains(s)
                Button {
                    if on { picked.remove(s) } else { picked.insert(s) }
                } label: {
                    VStack(spacing: 6) {
                        Image(systemName: s.symbol).font(.title2)
                        Text(s.label(lang)).font(.subheadline.weight(.semibold)).multilineTextAlignment(.center)
                    }
                    .foregroundStyle(on ? .white : (s.danger ? .red : .primary))
                    .frame(maxWidth: .infinity, minHeight: 92)
                    .padding(.horizontal, 4)
                    .background(on ? AnyShapeStyle((s.danger ? Color.red : Color.brand).gradient)
                                   : AnyShapeStyle(Color(.secondarySystemGroupedBackground)),
                                in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                }
                .buttonStyle(PressableStyle())
                .accessibilityLabel(s.id)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .sensoryFeedback(.selection, trigger: picked)

        TextField(lang.t("ಇಲ್ಲಿ ಬರೆಯಿರಿ, ಅಥವಾ ಕೀಬೋರ್ಡ್‌ನ ಮೈಕ್ ಒತ್ತಿ ಮಾತನಾಡಿ", "यहाँ लिखें, या कीबोर्ड का माइक दबाकर बोलें"),
                  text: $note, axis: .vertical)
            .lineLimit(2...5)
            .focused($noteFocused)
            .padding(16)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18, style: .continuous))

        Button { Task { await check() } } label: {
            HStack(spacing: 14) {
                if isChecking { ProgressView().tint(.white) } else { Image(systemName: "stethoscope").font(.title2) }
                VStack(alignment: .leading, spacing: 2) {
                    Text(lang.t("ಪರೀಕ್ಷಿಸಿ", "जाँचें")).font(.title3.bold())
                    Text(isChecking ? "Gemini is checking…" : "Check for danger signs").font(.footnote).opacity(0.85)
                }
                Spacer(minLength: 0)
            }
            .foregroundStyle(.white)
            .padding(18)
            .frame(maxWidth: .infinity, minHeight: 76)
            .background(Color.brand.gradient, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
        .buttonStyle(PressableStyle())
        .disabled(text.isEmpty || isChecking)

        Label(lang.t("ಇದು ರೋಗನಿರ್ಣಯವಲ್ಲ. ಅಪಾಯವಿದ್ದರೆ ತಕ್ಷಣ 108 ಗೆ ಕರೆ ಮಾಡಿ.", "यह जाँच निदान नहीं है। खतरा लगे तो तुरंत 108 पर कॉल करें।"),
              systemImage: "info.circle")
            .font(.footnote)
            .foregroundStyle(.secondary)
    }

    private func check() async {
        noteFocused = false
        isChecking = true
        defer { isChecking = false }
        do {
            result = try await api.checkSymptoms(text, lang: lang)
        } catch {
            // Offline: the danger list alone decides; anything else goes to the ASHA, never "fine".
            let danger = picked.contains(where: \.danger)
                || Symptom.all.filter(\.danger).contains { note.localizedCaseInsensitiveContains($0.label(lang)) || note.localizedCaseInsensitiveContains($0.id) }
            result = SymptomCheck(risk: danger ? "high" : "medium", confidence: 1,
                                  adviceLocal: danger
                                      ? lang.t("ಇದು ಅಪಾಯದ ಲಕ್ಷಣ. ಈಗಲೇ 108 ಗೆ ಕರೆ ಮಾಡಿ.", "यह खतरे का संकेत है। अभी 108 पर कॉल करें।")
                                      : lang.t("ಇಂಟರ್ನೆಟ್ ಇಲ್ಲ. ದಯವಿಟ್ಟು ನಿಮ್ಮ ಆಶಾ ಕಾರ್ಯಕರ್ತೆಗೆ ಕರೆ ಮಾಡಿ.", "इंटरनेट नहीं है। कृपया अपनी आशा दीदी को फ़ोन करें।"),
                                  alertSent: false, decidedBy: "offline", latencyMs: 0)
        }
    }
}

// MARK: - Result

private struct ResultPanel: View {
    let result: SymptomCheck
    let lang: Language
    @ObservedObject var speaker: Speaker
    let api: API
    let call108: () -> Void
    let showCentres: () -> Void

    private var style: (color: Color, symbol: String, title: String, english: String) {
        switch result.risk {
        case "high": (.red, "exclamationmark.triangle.fill", lang.t("ತುರ್ತು! ತಕ್ಷಣ ಸಹಾಯ ಪಡೆಯಿರಿ", "खतरा! तुरंत मदद लें"), "Danger sign: get help now")
        case "medium": (.orange, "figure.walk.motion", lang.t("ಇಂದೇ ಪರೀಕ್ಷೆ ಬೇಕು", "आज ही जाँच ज़रूरी"), "Needs a check today")
        default: (.green, "checkmark.seal.fill", lang.t("ಚಿಂತೆ ಬೇಡ", "घबराएँ नहीं"), "No danger signs found")
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .top) {
                    Image(systemName: style.symbol).font(.largeTitle).accessibilityHidden(true)
                    Spacer()
                    Button {
                        Task { await speaker.toggle(result.adviceLocal, id: "advice", lang: lang, api: api) }
                    } label: {
                        SpeakIcon(isLoading: speaker.loadingID == "advice", isPlaying: speaker.playingID == "advice",
                                  tint: style.color, size: 22)
                            .frame(width: 56, height: 56)
                            .background(.white, in: .circle)
                    }
                    .buttonStyle(PressableStyle())
                    .accessibilityLabel("Listen to the advice")
                }
                Text(style.title).font(.title.bold())
                Text(style.english).font(.subheadline).opacity(0.85)
                Text(result.adviceLocal).font(.title3.weight(.medium)).fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(.white)
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(style.color.gradient, in: RoundedRectangle(cornerRadius: 26, style: .continuous))

            if result.risk == "high" {
                ActionButton(title: lang.t("108 ಗೆ ಕರೆ ಮಾಡಿ", "108 पर कॉल करें"), subtitle: "Call ambulance",
                             symbol: "phone.fill", color: .red, action: call108)
            }
            if result.risk != "low" {
                ActionButton(title: lang.t("ಹತ್ತಿರದ ಆರೋಗ್ಯ ಕೇಂದ್ರ", "पास का स्वास्थ्य केंद्र"), subtitle: "Nearest health centre",
                             symbol: "cross.case.fill", color: .blue, action: showCentres)
            }

            if result.alertSent {
                Label {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(lang.t("ಆಶಾ ಕಾರ್ಯಕರ್ತೆಗೆ ಸಂದೇಶ ಹೋಗಿದೆ", "आशा दीदी को खबर भेज दी गई है")).font(.headline)
                        Text("Alert sent to your ASHA health worker").font(.footnote).foregroundStyle(.secondary)
                    }
                } icon: {
                    Image(systemName: "checkmark.message.fill").foregroundStyle(.green).font(.title2)
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            }

            // Judges see how the decision was made.
            Label(source, systemImage: "sparkles")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .onAppear {
            Task { await speaker.toggle(result.adviceLocal, id: "advice", lang: lang, api: api) }  // speak it right away
        }
    }

    private var source: String {
        switch result.decidedBy {
        case "gemini-decision-1":
            "Gemini Decision 1 · \(Int(result.confidence * 100))% sure · \(String(format: "%.1f", Double(result.latencyMs) / 1000)) s"
        case "keywords": "Safety word list (Gemini unavailable)"
        default: "Offline safety check"
        }
    }
}

private struct ActionButton: View {
    let title: String
    let subtitle: String
    let symbol: String
    let color: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: symbol).font(.title2)
                    .frame(width: 48, height: 48)
                    .background(.white.opacity(0.2), in: .circle)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.title3.bold())
                    Text(subtitle).font(.footnote).opacity(0.85)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.headline).opacity(0.7)
            }
            .foregroundStyle(.white)
            .padding(16)
            .frame(maxWidth: .infinity, minHeight: 76)
            .background(color.gradient, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
        .buttonStyle(PressableStyle())
    }
}

/// Entry point shown on the home and result screens.
struct UnwellButton: View {
    let lang: Language
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 16) {
                Image(systemName: "stethoscope")
                    .font(.title2)
                    .frame(width: 48, height: 48)
                    .background(Color.red.opacity(0.12), in: .circle)
                VStack(alignment: .leading, spacing: 2) {
                    Text(lang.t("ಆರೋಗ್ಯ ತೊಂದರೆ ಇದೆಯೇ?", "तबीयत ठीक नहीं है?")).font(.title3.bold())
                    Text("Feeling unwell? Check danger signs").font(.footnote).opacity(0.8)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.headline).opacity(0.6)
            }
            .foregroundStyle(.red)
            .padding(16)
            .frame(maxWidth: .infinity, minHeight: 80)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(Color.red.opacity(0.35), lineWidth: 1.5)
            }
        }
        .buttonStyle(PressableStyle())
    }
}
