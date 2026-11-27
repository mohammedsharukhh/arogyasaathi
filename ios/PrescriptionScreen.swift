//  Main screen: snap a prescription, see one card per medicine, hear it in Kannada or Hindi.
//  Designed for someone who cannot read well: pictures for dose times, big buttons,
//  every label in the patient's language, everything can be heard aloud.

import SwiftUI
import PhotosUI
import AVFoundation

// MARK: - Design tokens

extension Color {
    static let brand = Color(red: 0.04, green: 0.52, blue: 0.45)   // calm medical teal
    /// One colour per medicine, so a patient can say "the blue one" without reading.
    static let medicinePalette: [Color] = [.blue, .purple, .pink, .indigo, .teal, .mint, .brown]
}

// MARK: - Words on screen follow the patient's language

extension Language {
    func t(_ kannada: String, _ hindi: String) -> String { self == .kannada ? kannada : hindi }
}

// MARK: - Dose times as pictures (sunrise, sun, sunset, moon)

enum DoseSlot: CaseIterable {
    case morning, afternoon, evening, night

    static func of(_ time: String) -> DoseSlot? {
        guard let hour = Int(time.split(separator: ":").first ?? "") else { return nil }
        switch hour {
        case 4..<11: return .morning
        case 11..<16: return .afternoon
        case 16..<20: return .evening
        case 0..<4, 20..<24: return .night
        default: return nil
        }
    }

    var symbol: String {
        switch self {
        case .morning: "sunrise.fill"
        case .afternoon: "sun.max.fill"
        case .evening: "sunset.fill"
        case .night: "moon.stars.fill"
        }
    }

    var color: Color {
        switch self {
        case .morning: .orange
        case .afternoon: .yellow
        case .evening: .pink
        case .night: .indigo
        }
    }

    var english: String {
        switch self {
        case .morning: "Morning"
        case .afternoon: "Afternoon"
        case .evening: "Evening"
        case .night: "Night"
        }
    }

    func label(_ lang: Language) -> String {
        switch self {
        case .morning: lang.t("ಬೆಳಿಗ್ಗೆ", "सुबह")
        case .afternoon: lang.t("ಮಧ್ಯಾಹ್ನ", "दोपहर")
        case .evening: lang.t("ಸಂಜೆ", "शाम")
        case .night: lang.t("ರಾತ್ರಿ", "रात")
        }
    }
}

extension Medicine {
    /// Picture for the medicine form, guessed from what the doctor wrote.
    var formSymbol: String {
        let s = (name + " " + dose).lowercased()
        if s.contains("inj") { return "syringe.fill" }
        if s.contains("drop") { return "eyedropper.halffull" }
        if s.contains("syrup") || s.contains("syp") || s.contains("susp") || s.contains(" ml") { return "drop.fill" }
        if s.contains("cream") || s.contains("oint") || s.contains("gel") { return "bandage.fill" }
        if s.contains("cap") { return "capsule.portrait.fill" }
        return "pills.fill"
    }

    func time(in slot: DoseSlot) -> String? { times.first { DoseSlot.of($0) == slot } }
    var otherTimes: [String] { times.filter { DoseSlot.of($0) == nil } }

    func food(_ lang: Language) -> (text: String, symbol: String) {
        switch withFood {
        case "before": (lang.t("ಊಟದ ಮೊದಲು", "खाने से पहले"), "fork.knife")
        case "after": (lang.t("ಊಟದ ನಂತರ", "खाने के बाद"), "fork.knife")
        case "any": (lang.t("ಯಾವಾಗ ಬೇಕಾದರೂ", "कभी भी"), "checkmark.circle")
        default: (lang.t("ಊಟದ ಬಗ್ಗೆ ವೈದ್ಯರನ್ನು ಕೇಳಿ", "खाने के बारे में डॉक्टर से पूछें"), "questionmark.circle")
        }
    }
}

// MARK: - Speaker: Gemini voice first (natural Kannada/Hindi), on-device voice if offline

@MainActor
final class Speaker: NSObject, ObservableObject, AVSpeechSynthesizerDelegate, AVAudioPlayerDelegate {
    /// Which item is speaking or fetching its voice; nil when silent.
    @Published private(set) var playingID: String?
    @Published private(set) var loadingID: String?
    private let synth = AVSpeechSynthesizer()
    private var player: AVAudioPlayer?
    private var cache: [String: Data] = [:]

    override init() {
        super.init()
        synth.delegate = self
        // Play even when the phone is on silent.
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio)
    }

    /// Tap once to play, tap again to stop.
    func toggle(_ text: String, id: String, lang: Language, api: API) async {
        if playingID == id || loadingID == id { stop(); return }
        stop()
        try? AVAudioSession.sharedInstance().setActive(true)
        let key = lang.rawValue + "|" + text
        loadingID = id
        var wav = cache[key]
        if wav == nil { wav = try? await api.speak(text, lang: lang) }
        guard loadingID == id else { return }   // stopped, or another item tapped, while loading
        loadingID = nil
        if let wav, let p = try? AVAudioPlayer(data: wav) {
            cache[key] = wav
            player = p
            p.delegate = self
            p.play()
            playingID = id
        } else if let voice = AVSpeechSynthesisVoice(language: lang.voiceCode) {
            let u = AVSpeechUtterance(string: text)
            u.voice = voice
            u.rate = 0.42
            synth.speak(u)
            playingID = id
        }
    }

    func stop() {
        loadingID = nil
        playingID = nil
        synth.stopSpeaking(at: .immediate)
        player?.stop()
    }

    nonisolated func speechSynthesizer(_ s: AVSpeechSynthesizer, didFinish u: AVSpeechUtterance) {
        Task { @MainActor in self.playingID = nil }
    }

    nonisolated func audioPlayerDidFinishPlaying(_ p: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor in self.playingID = nil }
    }
}

// MARK: - View model

@MainActor
final class PrescriptionViewModel: ObservableObject {
    enum Phase { case home, reading, result(Prescription), failed(String) }

    @Published var phase: Phase = .home
    @Published var image: UIImage?
    @Published var language: Language {
        didSet { UserDefaults.standard.set(language.rawValue, forKey: "language") }
    }
    let api = API()
    private var job: Task<Void, Never>?

    init() {
        language = Language(rawValue: UserDefaults.standard.string(forKey: "language") ?? "") ?? .kannada
    }

    var phaseKey: String {
        switch phase {
        case .home: "home"
        case .reading: "reading"
        case .result: "result"
        case .failed: "failed"
        }
    }

    func analyse(_ img: UIImage) {
        job?.cancel()
        image = img
        phase = .reading
        let lang = language
        job = Task {
            guard let jpeg = img.resized(maxSide: 1600).jpegData(compressionQuality: 0.6) else {
                phase = .failed("Could not read this image.")
                return
            }
            do {
                let rx = try await api.readPrescription(jpeg: jpeg, lang: lang)
                guard !Task.isCancelled else { return }
                phase = .result(rx)
            } catch {
                guard !Task.isCancelled else { return }
                phase = .failed(error.localizedDescription)
            }
        }
    }

    func retry() { if let image { analyse(image) } }

    func startOver() {
        job?.cancel()
        image = nil
        phase = .home
    }
}

private extension UIImage {
    func resized(maxSide: CGFloat) -> UIImage {
        let scale = min(1, maxSide / max(size.width, size.height))
        guard scale < 1 else { return self }
        let newSize = CGSize(width: size.width * scale, height: size.height * scale)
        return UIGraphicsImageRenderer(size: newSize).image { _ in draw(in: CGRect(origin: .zero, size: newSize)) }
    }
}

// MARK: - Main screen

struct PrescriptionScreen: View {
    @StateObject private var vm = PrescriptionViewModel()
    @StateObject private var speaker = Speaker()
    @State private var photoItem: PhotosPickerItem?
    @State private var showCamera = false
    @State private var showHealthCentres = false
    @State private var showSymptoms = false
    @State private var reminderState: ReminderState = .idle
    @State private var successCount = 0

    private var lang: Language { vm.language }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    switch vm.phase {
                    case .home:
                        home
                    case .reading:
                        if let img = vm.image { ScanningView(image: img, lang: lang) }
                    case .result(let rx):
                        result(rx)
                    case .failed(let message):
                        failure(message)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)
                .padding(.bottom, 32)
                .animation(.smooth, value: vm.phaseKey)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("ArogyaSaathi")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbar }
            .fullScreenCover(isPresented: $showCamera) {
                CameraPicker { vm.analyse($0) }.ignoresSafeArea()
            }
            .sheet(isPresented: $showHealthCentres) { NearestHealthCentreView() }
            .sheet(isPresented: $showSymptoms) { SymptomCheckView(lang: lang, api: vm.api) }
            .onChange(of: photoItem) { _, item in
                guard let item else { return }
                Task {
                    if let data = try? await item.loadTransferable(type: Data.self), let img = UIImage(data: data) {
                        vm.analyse(img)
                    }
                    photoItem = nil
                }
            }
            .onChange(of: vm.language) { _, _ in
                speaker.stop()
                if case .result = vm.phase { vm.retry() }   // re-explain the same photo in the new language
            }
            .onChange(of: vm.phaseKey) { _, key in
                speaker.stop()
                reminderState = .idle
                if key == "result" { successCount += 1 }
            }
            .sensoryFeedback(.success, trigger: successCount)
            #if DEBUG
            // Rehearsal: launch with `-demoImage /path/to/rx.jpg` to read a photo without tapping.
            .task {
                if let path = UserDefaults.standard.string(forKey: "demoImage"), let img = UIImage(contentsOfFile: path) {
                    vm.analyse(img)
                }
                if UserDefaults.standard.bool(forKey: "demoSymptoms") { showSymptoms = true }
            }
            #endif
        }
        .tint(.brand)
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        if vm.phaseKey != "home" {
            ToolbarItem(placement: .topBarLeading) {
                Button { vm.startOver() } label: { Image(systemName: "house.fill") }
                    .accessibilityLabel("Home")
            }
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Picker("Language", selection: $vm.language) {
                        ForEach(Language.allCases) { Text("\($0.label)  \($0.rawValue)").tag($0) }
                    }
                } label: {
                    Label(lang.label, systemImage: "character.bubble.fill").labelStyle(.titleAndIcon)
                }
                .accessibilityLabel("Language")
            }
        }
        ToolbarItem(placement: .topBarTrailing) {
            Button { showHealthCentres = true } label: { Image(systemName: "cross.case.fill") }
                .tint(.red)
                .accessibilityLabel("Nearest health centre")
        }
    }

    // MARK: Home

    private var home: some View {
        VStack(spacing: 24) {
            Hero(lang: lang)
            LanguageTiles(selection: $vm.language)
            HowItWorks(lang: lang)

            VStack(spacing: 12) {
                Button { showCamera = true } label: {
                    BigButtonLabel(title: lang.t("ಚೀಟಿಯ ಫೋಟೋ ತೆಗೆಯಿರಿ", "पर्ची की फोटो लें"),
                                   subtitle: "Take a photo of the prescription",
                                   symbol: "camera.fill", prominent: true)
                }
                .buttonStyle(PressableStyle())
                .disabled(!UIImagePickerController.isSourceTypeAvailable(.camera))

                PhotosPicker(selection: $photoItem, matching: .images) {
                    BigButtonLabel(title: lang.t("ಗ್ಯಾಲರಿಯಿಂದ ಆರಿಸಿ", "गैलरी से चुनें"),
                                   subtitle: "Choose from photos",
                                   symbol: "photo.on.rectangle.angled", prominent: false)
                }
                .buttonStyle(PressableStyle())
            }

            UnwellButton(lang: lang) { showSymptoms = true }

            Label(lang.t("ಇದು ಮಾಹಿತಿ ಮಾತ್ರ, ರೋಗನಿರ್ಣಯವಲ್ಲ", "यह केवल जानकारी है, निदान नहीं"),
                  systemImage: "info.circle")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
    }

    // MARK: Result

    @ViewBuilder
    private func result(_ rx: Prescription) -> some View {
        ResultHeader(image: vm.image, count: rx.medicines.count, lang: lang)

        if !rx.unclearItems.isEmpty {
            UnclearBox(items: rx.unclearItems, lang: lang, speaker: speaker, api: vm.api)
        }

        if rx.medicines.isEmpty {
            EmptyCard(lang: lang)
        } else {
            let allText = rx.medicines.map { "\($0.name). \($0.explanationLocal)" }.joined(separator: " ")
            PlayAllButton(lang: lang, isLoading: speaker.loadingID == "all", isPlaying: speaker.playingID == "all") {
                Task { await speaker.toggle(allText, id: "all", lang: lang, api: vm.api) }
            }

            ForEach(Array(rx.medicines.enumerated()), id: \.offset) { i, med in
                MedicineCard(medicine: med,
                             tint: Color.medicinePalette[i % Color.medicinePalette.count],
                             lang: lang,
                             isLoading: speaker.loadingID == "med-\(i)",
                             isPlaying: speaker.playingID == "med-\(i)") {
                    Task { await speaker.toggle(med.explanationLocal, id: "med-\(i)", lang: lang, api: vm.api) }
                }
            }
        }

        if rx.medicines.contains(where: { !$0.times.isEmpty }) {
            ReminderCard(lang: lang, state: reminderState) {
                Task {
                    reminderState = .working
                    do {
                        reminderState = .done(try await Reminders.schedule(rx.medicines, lang: lang, api: vm.api))
                    } catch Reminders.Failure.denied {
                        reminderState = .denied
                    } catch {
                        reminderState = .failed
                    }
                }
            } tryNow: {
                Task { await Reminders.tryOneNow() }
            }
        }

        if !rx.medicines.isEmpty {
            TeachBackCard(medicines: rx.medicines, lang: lang, api: vm.api, speaker: speaker)
                .id(vm.image)   // fresh card for each new prescription
        }

        if !rx.warning.isEmpty {
            Label(rx.warning, systemImage: "heart.text.square")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }

        UnwellButton(lang: lang) { showSymptoms = true }

        Button { vm.startOver() } label: {
            BigButtonLabel(title: lang.t("ಇನ್ನೊಂದು ಚೀಟಿ", "नई पर्ची"),
                           subtitle: "Scan another prescription",
                           symbol: "doc.viewfinder", prominent: false)
        }
        .buttonStyle(PressableStyle())
    }

    // MARK: Failure

    private func failure(_ message: String) -> some View {
        VStack(spacing: 16) {
            Image(systemName: "doc.text.magnifyingglass")
                .font(.system(size: 56))
                .foregroundStyle(.orange)
                .padding(.top, 24)
                .accessibilityHidden(true)
            Text(lang.t("ಓದಲು ಆಗಲಿಲ್ಲ. ಬೆಳಕಿನಲ್ಲಿ ಮತ್ತೆ ಫೋಟೋ ತೆಗೆಯಿರಿ.", "पढ़ नहीं पाए। रोशनी में फिर से फोटो लें।"))
                .font(.title3.bold())
                .multilineTextAlignment(.center)
            Text("Couldn't read the prescription. Check the internet and try again in good light.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Text(message.prefix(160))
                .font(.caption2)
                .foregroundStyle(.tertiary)
                .multilineTextAlignment(.center)

            Button { vm.retry() } label: {
                BigButtonLabel(title: lang.t("ಮತ್ತೆ ಪ್ರಯತ್ನಿಸಿ", "फिर से कोशिश करें"),
                               subtitle: "Try again", symbol: "arrow.clockwise", prominent: true)
            }
            .buttonStyle(PressableStyle())

            Button { vm.startOver() } label: {
                BigButtonLabel(title: lang.t("ಹೊಸ ಫೋಟೋ", "नई फोटो"),
                               subtitle: "New photo", symbol: "camera", prominent: false)
            }
            .buttonStyle(PressableStyle())
        }
    }
}

// MARK: - Home pieces

private struct Hero: View {
    let lang: Language
    @ScaledMetric private var iconSize = 52.0

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "heart.text.square.fill")
                .font(.system(size: iconSize))
                .foregroundStyle(.white)
                .padding(22)
                .background(Color.brand.gradient, in: .circle)
                .shadow(color: .brand.opacity(0.35), radius: 16, y: 8)
                .accessibilityHidden(true)
            Text(lang.t("ನಿಮ್ಮ ಔಷಧಿ, ನಿಮ್ಮ ಭಾಷೆಯಲ್ಲಿ", "आपकी दवा, आपकी भाषा में"))
                .font(.title.bold())
                .multilineTextAlignment(.center)
            Text("Your prescription, read aloud in your language")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 12)
    }
}

private struct LanguageTiles: View {
    @Binding var selection: Language

    var body: some View {
        HStack(spacing: 12) {
            ForEach(Language.allCases) { lang in
                let selected = lang == selection
                Button { selection = lang } label: {
                    VStack(spacing: 4) {
                        Text(lang.label).font(.title2.bold())
                        Text(lang.rawValue).font(.caption).foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, minHeight: 72)
                    .background(selected ? Color.brand.opacity(0.14) : Color(.secondarySystemGroupedBackground),
                                in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .strokeBorder(selected ? Color.brand : .clear, lineWidth: 2)
                    }
                    .overlay(alignment: .topTrailing) {
                        if selected {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(Color.brand)
                                .padding(8)
                        }
                    }
                }
                .buttonStyle(PressableStyle())
                .foregroundStyle(.primary)
                .accessibilityLabel(lang.rawValue)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .sensoryFeedback(.selection, trigger: selection)
    }
}

private struct HowItWorks: View {
    let lang: Language

    var body: some View {
        let steps: [(String, String)] = [
            ("camera.viewfinder", lang.t("ಫೋಟೋ", "फोटो")),
            ("pills.fill", lang.t("ಔಷಧಿ", "दवा")),
            ("speaker.wave.2.fill", lang.t("ಕೇಳಿ", "सुनें")),
        ]
        HStack(alignment: .top, spacing: 0) {
            ForEach(Array(steps.enumerated()), id: \.offset) { i, step in
                VStack(spacing: 8) {
                    Image(systemName: step.0)
                        .font(.title2)
                        .foregroundStyle(Color.brand)
                        .frame(width: 56, height: 56)
                        .background(Color.brand.opacity(0.12), in: .circle)
                    Text(step.1).font(.subheadline.weight(.semibold))
                }
                .frame(maxWidth: .infinity)
                if i < steps.count - 1 {
                    Image(systemName: "arrow.right")
                        .font(.caption.bold())
                        .foregroundStyle(.tertiary)
                        .padding(.top, 22)
                }
            }
        }
        .padding(.vertical, 16)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Take a photo, see your medicines, listen to them")
    }
}

// MARK: - Reading state

private struct ScanningView: View {
    let image: UIImage
    let lang: Language
    @State private var sweep = false
    @State private var step = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var steps: [String] {
        [lang.t("ಕೈಬರಹ ಓದುತ್ತಿದ್ದೇವೆ…", "लिखावट पढ़ रहे हैं…"),
         lang.t("ಔಷಧಿಗಳನ್ನು ಹುಡುಕುತ್ತಿದ್ದೇವೆ…", "दवाइयाँ ढूँढ रहे हैं…"),
         lang.t("ಕನ್ನಡದಲ್ಲಿ ಬರೆಯುತ್ತಿದ್ದೇವೆ…", "हिंदी में समझा रहे हैं…")]
    }

    var body: some View {
        VStack(spacing: 20) {
            Image(uiImage: image)
                .resizable()
                .scaledToFit()
                .frame(maxHeight: 360)
                .overlay {
                    GeometryReader { geo in
                        LinearGradient(colors: [.clear, Color.brand.opacity(0.55), .clear],
                                       startPoint: .top, endPoint: .bottom)
                            .frame(height: 90)
                            .offset(y: sweep ? geo.size.height - 90 : 0)
                    }
                    .opacity(reduceMotion ? 0 : 1)
                }
                .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                .shadow(color: .black.opacity(0.15), radius: 14, y: 6)
                .accessibilityHidden(true)
                .onAppear {
                    guard !reduceMotion else { return }
                    withAnimation(.easeInOut(duration: 1.6).repeatForever(autoreverses: true)) { sweep = true }
                }

            HStack(spacing: 12) {
                ProgressView().controlSize(.large)
                VStack(alignment: .leading, spacing: 2) {
                    Text(steps[step])
                        .font(.title3.bold())
                        .contentTransition(.opacity)
                    Text("Gemini is reading your prescription")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(18)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .accessibilityElement(children: .combine)
        }
        .padding(.top, 8)
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(2.5))
                withAnimation { step = (step + 1) % steps.count }
            }
        }
    }
}

// MARK: - Result pieces

private struct ResultHeader: View {
    let image: UIImage?
    let count: Int
    let lang: Language

    var body: some View {
        HStack(spacing: 16) {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 64, height: 64)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text("\(count) " + lang.t("ಔಷಧಿಗಳು", "दवाइयाँ"))
                    .font(.title.bold())
                Text(count == 1 ? "1 medicine found" : "\(count) medicines found")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(.top, 8)
        .accessibilityElement(children: .combine)
    }
}

private struct PlayAllButton: View {
    let lang: Language
    let isLoading: Bool
    let isPlaying: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                SpeakIcon(isLoading: isLoading, isPlaying: isPlaying, tint: .white, size: 26)
                VStack(alignment: .leading, spacing: 2) {
                    Text(isPlaying ? lang.t("ನಿಲ್ಲಿಸಿ", "रोकें") : lang.t("ಎಲ್ಲವನ್ನೂ ಕೇಳಿ", "सब सुनें"))
                        .font(.title3.bold())
                    Text(isPlaying ? "Stop" : "Listen to all medicines")
                        .font(.footnote)
                        .opacity(0.85)
                }
                Spacer(minLength: 0)
            }
            .foregroundStyle(.white)
            .padding(18)
            .frame(maxWidth: .infinity, minHeight: 76)
            .background(Color.green.gradient, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel(isPlaying ? "Stop" : "Listen to all medicines")
    }
}

private struct MedicineCard: View {
    let medicine: Medicine
    let tint: Color
    let lang: Language
    let isLoading: Bool
    let isPlaying: Bool
    let onPlay: () -> Void
    @ScaledMetric private var badge = 52.0

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top, spacing: 14) {
                Image(systemName: medicine.formSymbol)
                    .font(.title2)
                    .foregroundStyle(.white)
                    .frame(width: badge, height: badge)
                    .background(tint.gradient, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    Text(medicine.name).font(.title3.bold())
                    Text(medicine.purpose).font(.subheadline).foregroundStyle(.secondary)
                }
                Spacer(minLength: 8)
                Button(action: onPlay) {
                    SpeakIcon(isLoading: isLoading, isPlaying: isPlaying, tint: .white, size: 24)
                        .frame(width: badge + 8, height: badge + 8)
                        .background(isPlaying ? Color.green.gradient : tint.gradient, in: .circle)
                }
                .buttonStyle(PressableStyle())
                .accessibilityLabel(isPlaying ? "Stop" : "Listen to \(medicine.name)")
            }

            Text(medicine.explanationLocal)
                .font(.body)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)

            DoseStrip(medicine: medicine, lang: lang)

            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) { chips }
                VStack(alignment: .leading, spacing: 8) { chips }
            }
        }
        .padding(18)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(tint.opacity(0.25), lineWidth: 1.5)
        }
    }

    @ViewBuilder
    private var chips: some View {
        let food = medicine.food(lang)
        Chip(text: medicine.dose, symbol: "pills", color: tint)
        Chip(text: food.text, symbol: food.symbol, color: .orange)
        if let days = medicine.durationDays {
            Chip(text: "\(days) " + lang.t("ದಿನ", "दिन"), symbol: "calendar", color: .blue)
        }
        ForEach(medicine.otherTimes, id: \.self) { Chip(text: $0, symbol: "clock", color: .gray) }
    }
}

/// Four picture tiles; lit ones are when to take the medicine.
private struct DoseStrip: View {
    let medicine: Medicine
    let lang: Language
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: typeSize.isAccessibilitySize ? 2 : 4)
        LazyVGrid(columns: columns, spacing: 8) {
            ForEach(DoseSlot.allCases, id: \.self) { slot in
                let time = medicine.time(in: slot)
                let active = time != nil
                VStack(spacing: 4) {
                    Image(systemName: slot.symbol)
                        .font(.title2)
                        .symbolRenderingMode(.multicolor)
                    Text(slot.label(lang)).font(.caption.bold()).lineLimit(1).minimumScaleFactor(0.7)
                    Text(time ?? "—").font(.caption2.monospacedDigit()).foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .background(active ? slot.color.opacity(0.18) : Color(.tertiarySystemFill),
                            in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(active ? slot.color : .clear, lineWidth: 1.5)
                }
                .overlay(alignment: .topTrailing) {
                    if active {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.caption)
                            .foregroundStyle(.green)
                            .padding(4)
                    }
                }
                .opacity(active ? 1 : 0.4)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(active ? "\(slot.english), take at \(time ?? "")" : "\(slot.english), not needed")
            }
        }
    }
}

private struct Chip: View {
    let text: String
    let symbol: String
    let color: Color

    var body: some View {
        Label {
            Text(text).foregroundStyle(.primary)
        } icon: {
            Image(systemName: symbol).foregroundStyle(color)
        }
        .font(.subheadline.weight(.semibold))
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(color.opacity(0.12), in: Capsule())
    }
}

private struct UnclearBox: View {
    let items: [String]
    let lang: Language
    @ObservedObject var speaker: Speaker
    let api: API

    private var heading: String {
        lang.t("ಇವು ಸ್ಪಷ್ಟವಾಗಿಲ್ಲ. ದಯವಿಟ್ಟು ವೈದ್ಯರು ಅಥವಾ ಔಷಧಿ ಅಂಗಡಿಯವರನ್ನು ಕೇಳಿ.",
               "ये साफ़ नहीं हैं। कृपया डॉक्टर या दवा दुकान वाले से पूछें।")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.title2)
                    .foregroundStyle(.orange)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(heading).font(.headline)
                    Text("Please confirm with your doctor or pharmacist")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                Button {
                    Task { await speaker.toggle(heading, id: "unclear", lang: lang, api: api) }
                } label: {
                    SpeakIcon(isLoading: speaker.loadingID == "unclear", isPlaying: speaker.playingID == "unclear",
                              tint: .white, size: 18)
                        .frame(width: 44, height: 44)
                        .background(Color.orange.gradient, in: .circle)
                }
                .buttonStyle(PressableStyle())
                .accessibilityLabel("Listen to the warning")
            }
            ForEach(items, id: \.self) { item in
                Label(item, systemImage: "questionmark.circle.fill")
                    .font(.callout)
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(.primary)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.orange.opacity(0.13), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(Color.orange.opacity(0.5), lineWidth: 1.5)
        }
    }
}

private struct EmptyCard: View {
    let lang: Language

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: "pills").font(.largeTitle).foregroundStyle(.secondary)
            Text(lang.t("ಔಷಧಿ ಸಿಗಲಿಲ್ಲ", "कोई दवा नहीं मिली")).font(.title3.bold())
            Text("No medicines found. Take the photo again, closer and in good light.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(24)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }
}

// MARK: - Shared controls

struct SpeakIcon: View {
    let isLoading: Bool
    let isPlaying: Bool
    let tint: Color
    let size: CGFloat

    var body: some View {
        Group {
            if isLoading {
                ProgressView().tint(tint)
            } else {
                Image(systemName: isPlaying ? "speaker.wave.3.fill" : "play.fill")
                    .font(.system(size: size, weight: .bold))
                    .symbolEffect(.variableColor.iterative, isActive: isPlaying)
                    .contentTransition(.symbolEffect(.replace))
                    .foregroundStyle(tint)
            }
        }
        .frame(minWidth: size + 8, minHeight: size + 8)
    }
}

private struct BigButtonLabel: View {
    let title: String
    let subtitle: String
    let symbol: String
    let prominent: Bool

    var body: some View {
        HStack(spacing: 16) {
            Image(systemName: symbol)
                .font(.title2)
                .frame(width: 48, height: 48)
                .background(prominent ? Color.white.opacity(0.2) : Color.brand.opacity(0.12), in: .circle)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.title3.bold())
                Text(subtitle).font(.footnote).opacity(0.8)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right").font(.headline).opacity(0.6)
        }
        .foregroundStyle(prominent ? Color.white : Color.brand)
        .padding(16)
        .frame(maxWidth: .infinity, minHeight: 80)
        .background {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(prominent ? AnyShapeStyle(Color.brand.gradient) : AnyShapeStyle(Color(.secondarySystemGroupedBackground)))
        }
        .overlay {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .strokeBorder(prominent ? .clear : Color.brand.opacity(0.35), lineWidth: 1.5)
        }
        .shadow(color: prominent ? Color.brand.opacity(0.3) : .clear, radius: 12, y: 6)
        .accessibilityElement(children: .combine)
    }
}

struct PressableStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .opacity(isEnabled ? 1 : 0.45)
            .animation(.snappy(duration: 0.2), value: configuration.isPressed)
    }
}
