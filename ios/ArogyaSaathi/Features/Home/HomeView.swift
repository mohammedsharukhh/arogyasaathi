import SwiftUI
import PhotosUI

private struct ScanRequest: Identifiable {
    let id = UUID()
    let image: UIImage
}

/// Home: greeting, the big scan card, the next dose, quick actions and the last prescription.
struct HomeView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.openURL) private var openURL
    @State private var vm = HomeViewModel()
    @State private var showCamera = false
    @State private var cameraImage: UIImage?
    @State private var photoItem: PhotosPickerItem?
    @State private var scan: ScanRequest?
    @State private var route: Route?
    @State private var showIdentify = false

    private enum Route: Hashable { case symptoms, centres, saved(SavedPrescription) }

    var body: some View {
        let lang = app.language
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    header(lang)
                    heroCard(lang)
                    nextDoseCard(lang)
                    quickActions(lang)
                    if let saved = app.store.current { recentCard(saved, lang: lang) }
                    Label(lang.t("Guidance only, never a diagnosis. Always follow your doctor.",
                                 "ಇದು ಮಾಹಿತಿ ಮಾತ್ರ, ರೋಗನಿರ್ಣಯವಲ್ಲ. ವೈದ್ಯರ ಸಲಹೆ ಪಾಲಿಸಿ.",
                                 "यह केवल जानकारी है, निदान नहीं। डॉक्टर की सलाह मानें।"),
                          systemImage: "info.circle")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 32)
            }
            .background(Color(.systemGroupedBackground))
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(item: $route) { route in
                switch route {
                case .symptoms: SymptomCheckView()
                case .centres: NearestHealthCentreView()
                case .saved(let saved):
                    PrescriptionResultView(prescription: saved.prescription, image: nil,
                                           explanationLanguage: saved.language, date: saved.date)
                }
            }
        }
        .fullScreenCover(isPresented: $showCamera, onDismiss: {
            if let img = cameraImage { scan = ScanRequest(image: img); cameraImage = nil }
        }) {
            PrescriptionCamera { cameraImage = $0 }
        }
        .fullScreenCover(item: $scan) { ScanFlowView(image: $0.image) }
        .sheet(isPresented: $showIdentify) { IdentifyMedicineView() }
        .onChange(of: photoItem) { _, item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self), let img = UIImage(data: data) {
                    scan = ScanRequest(image: img)
                }
                photoItem = nil
            }
        }
        #if DEBUG
        .task {
            // Rehearsal: `-demoImage /path/to/rx.jpg` reads a photo without tapping.
            if let path = UserDefaults.standard.string(forKey: "demoImage"), let img = UIImage(contentsOfFile: path) {
                scan = ScanRequest(image: img)
            }
            if UserDefaults.standard.bool(forKey: "demoSymptoms") { route = .symptoms }
            if UserDefaults.standard.bool(forKey: "demoCentres") { route = .centres }
        }
        #endif
    }

    // MARK: Sections

    private func guide(_ lang: Language) -> String {
        vm.greeting(lang) + ". " + lang.t(
            "To understand your medicines, press the camera button and take a photo of your prescription. Your doses for today are in Today. If you feel unwell, press Feeling unwell.",
            "ನಿಮ್ಮ ಔಷಧಿಗಳನ್ನು ತಿಳಿಯಲು ಕ್ಯಾಮೆರಾ ಬಟನ್ ಒತ್ತಿ ಚೀಟಿಯ ಫೋಟೋ ತೆಗೆಯಿರಿ. ಇಂದಿನ ಡೋಸ್‌ಗಳು ಇಂದು ವಿಭಾಗದಲ್ಲಿವೆ. ಆರೋಗ್ಯ ಸರಿಯಿಲ್ಲದಿದ್ದರೆ ಆರೋಗ್ಯ ತೊಂದರೆ ಬಟನ್ ಒತ್ತಿ.",
            "अपनी दवाइयाँ समझने के लिए कैमरा बटन दबाकर पर्ची की फोटो लें। आज की खुराक आज वाले हिस्से में है। तबीयत ठीक न हो तो तबीयत ठीक नहीं बटन दबाएँ।")
    }

    private func header(_ lang: Language) -> some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 2) {
                Text(Date.now.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(lang.locale)))
                    .font(.subheadline).foregroundStyle(.secondary)
                Text(vm.greeting(lang)).font(.largeTitle.bold())
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 8) {
                LanguageMenu()
                SpeakButton(text: guide(lang), id: "home-guide", diameter: 44)
                    .accessibilityLabel("Explain this screen")
            }
        }
        .padding(.top, 12)
    }

    private func heroCard(_ lang: Language) -> some View {
        let canUseCamera = UIImagePickerController.isSourceTypeAvailable(.camera)
        return VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top) {
                Image(systemName: "doc.text.viewfinder")
                    .font(.system(size: 30, weight: .semibold))
                    .frame(width: 64, height: 64)
                    .background(.white.opacity(0.18), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                Spacer()
                Label("Gemini 4", systemImage: "sparkles")
                    .font(.caption.bold())
                    .padding(.horizontal, 10).padding(.vertical, 6)
                    .background(.white.opacity(0.18), in: Capsule())
            }
            VStack(alignment: .leading, spacing: 6) {
                Text(lang.t("Scan your prescription", "ನಿಮ್ಮ ಔಷಧಿ ಚೀಟಿಯನ್ನು ಸ್ಕ್ಯಾನ್ ಮಾಡಿ", "अपनी पर्ची स्कैन करें"))
                    .font(.title.bold())
                    .fixedSize(horizontal: false, vertical: true)
                Text(lang.t("Gemini reads it, even handwriting, and explains every medicine aloud.",
                            "ಕೈಬರಹವನ್ನೂ ಜೆಮಿನಿ ಓದಿ, ಪ್ರತಿ ಔಷಧಿಯನ್ನು ಜೋರಾಗಿ ವಿವರಿಸುತ್ತದೆ.",
                            "जेमिनी लिखावट भी पढ़ता है और हर दवा बोलकर समझाता है।"))
                    .font(.callout).opacity(0.9)
            }
            HStack(spacing: 12) {
                Button { showCamera = true } label: {
                    Label(lang.t("Camera", "ಕ್ಯಾಮೆರಾ", "कैमरा"), systemImage: "camera.fill")
                        .font(.headline)
                        .foregroundStyle(Theme.brandDeep)
                        .frame(maxWidth: .infinity, minHeight: 56)
                        .background(.white, in: Capsule())
                }
                .buttonStyle(PressableStyle())
                .disabled(!canUseCamera)
                PhotosPicker(selection: $photoItem, matching: .images) {
                    Label(lang.t("Photos", "ಗ್ಯಾಲರಿ", "गैलरी"), systemImage: "photo.on.rectangle.angled")
                        .font(.headline)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity, minHeight: 56)
                        .background(.white.opacity(0.2), in: Capsule())
                        .overlay { Capsule().strokeBorder(.white.opacity(0.5), lineWidth: 1) }
                }
                .buttonStyle(PressableStyle())
            }
        }
        .foregroundStyle(.white)
        .padding(22)
        .background {
            ZStack {
                Theme.hero
                Circle().fill(.white.opacity(0.08)).frame(width: 260).offset(x: 150, y: -110)
                Circle().fill(Theme.saffron.opacity(0.18)).frame(width: 160).offset(x: 170, y: 120)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
        .shadow(color: Theme.brand.opacity(0.35), radius: 22, y: 10)
    }

    @ViewBuilder
    private func nextDoseCard(_ lang: Language) -> some View {
        if let next = vm.nextDoses(app.store), let slot = DoseSlot.of(next.time) {
            Button { app.selectedTab = .today } label: {
                HStack(spacing: 16) {
                    Image(systemName: slot.symbol)
                        .font(.title)
                        .symbolRenderingMode(.multicolor)
                        .frame(width: 60, height: 60)
                        .background(slot.color.opacity(0.16), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    VStack(alignment: .leading, spacing: 4) {
                        Text(lang.t("Next dose", "ಮುಂದಿನ ಡೋಸ್", "अगली खुराक")).font(.subheadline).foregroundStyle(.secondary)
                        Text("\(slot.label(lang)) · \(next.time)").font(.title3.bold())
                        HStack(spacing: 6) {
                            ForEach(next.doses.prefix(4)) { d in
                                Circle().fill(Theme.medicineColor(d.medicineIndex)).frame(width: 10, height: 10)
                            }
                            Text(next.doses.map(\.medicine.name).joined(separator: ", "))
                                .font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
                        }
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right").foregroundStyle(.tertiary)
                }
                .foregroundStyle(.primary)
                .card()
            }
            .buttonStyle(PressableStyle())
        } else if vm.allDoneToday(app.store) {
            HStack(spacing: 14) {
                Image(systemName: "checkmark.seal.fill").font(.largeTitle).foregroundStyle(.green)
                VStack(alignment: .leading, spacing: 2) {
                    Text(lang.t("All doses done today", "ಇಂದಿನ ಎಲ್ಲಾ ಡೋಸ್ ಮುಗಿದಿದೆ", "आज की सारी खुराक हो गई")).font(.headline)
                    Text(lang.t("Well done. See you tomorrow.", "ಬಹಳ ಚೆನ್ನಾಗಿದೆ. ನಾಳೆ ಸಿಗೋಣ.", "शाबाश। कल मिलते हैं।"))
                        .font(.subheadline).foregroundStyle(.secondary)
                }
            }
            .card()
        }
    }

    private func quickActions(_ lang: Language) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: lang.t("Quick help", "ತ್ವರಿತ ಸಹಾಯ", "तुरंत मदद"))
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                Button { route = .symptoms } label: {
                    ActionTile(title: lang.t("Feeling unwell?", "ಆರೋಗ್ಯ ತೊಂದರೆ?", "तबीयत ठीक नहीं?"), symbol: "stethoscope", tint: Theme.danger)
                }
                Button { openURL(URL(string: "tel://108")!) } label: {
                    ActionTile(title: lang.t("Call 108", "108 ಕರೆ", "108 कॉल"), symbol: "phone.fill", tint: Theme.danger, filled: true)
                }
                Button { showIdentify = true } label: {
                    ActionTile(title: lang.t("Which medicine is this?", "ಇದು ಯಾವ ಔಷಧಿ?", "यह कौन सी दवा है?"), symbol: "pills.circle.fill", tint: Theme.brand)
                }
                Button { route = .centres } label: {
                    ActionTile(title: lang.t("Health centre", "ಆರೋಗ್ಯ ಕೇಂದ್ರ", "स्वास्थ्य केंद्र"), symbol: "map.fill", tint: .blue)
                }
                Button {
                    if let url = app.ashaCallURL { openURL(url) } else { app.selectedTab = .settings }
                } label: {
                    ActionTile(title: app.ashaName.isEmpty ? lang.t("My ASHA worker", "ನನ್ನ ಆಶಾ ಕಾರ್ಯಕರ್ತೆ", "मेरी आशा दीदी")
                                                           : lang.t("Call \(app.ashaName)", "\(app.ashaName) ಗೆ ಕರೆ", "\(app.ashaName) को कॉल"),
                               symbol: "person.crop.circle.badge.checkmark", tint: .green)
                }
                Button { app.selectedTab = .today } label: {
                    ActionTile(title: lang.t("Today's medicines", "ಇಂದಿನ ಔಷಧಿ", "आज की दवाइयाँ"), symbol: "checklist", tint: .purple)
                }
            }
            .buttonStyle(PressableStyle())
        }
    }

    private func recentCard(_ saved: SavedPrescription, lang: Language) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: lang.t("Your prescription", "ನಿಮ್ಮ ಚೀಟಿ", "आपकी पर्ची"))
            Button { route = .saved(saved) } label: {
                HStack(spacing: 14) {
                    Image(systemName: "doc.text.fill")
                        .font(.title2)
                        .foregroundStyle(Theme.brand)
                        .frame(width: 56, height: 56)
                        .background(Theme.brand.opacity(0.12), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    VStack(alignment: .leading, spacing: 4) {
                        Text(lang.t("\(saved.prescription.medicines.count) medicines",
                                    "\(saved.prescription.medicines.count) ಔಷಧಿಗಳು",
                                    "\(saved.prescription.medicines.count) दवाइयाँ"))
                            .font(.headline)
                        Text(saved.date.formatted(date: .abbreviated, time: .shortened)).font(.subheadline).foregroundStyle(.secondary)
                        HStack(spacing: 5) {
                            ForEach(Array(saved.prescription.medicines.prefix(6).enumerated()), id: \.offset) { i, _ in
                                Circle().fill(Theme.medicineColor(i)).frame(width: 9, height: 9)
                            }
                        }
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right").foregroundStyle(.tertiary)
                }
                .foregroundStyle(.primary)
                .card()
            }
            .buttonStyle(PressableStyle())
        }
    }
}
