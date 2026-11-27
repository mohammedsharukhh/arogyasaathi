import SwiftUI
import PhotosUI

/// Show a medicine strip/bottle to the camera; hear which of your medicines it is and when to take it.
struct IdentifyMedicineView: View {
    @Environment(AppModel.self) private var app
    @EnvironmentObject private var speaker: Speaker
    @Environment(\.dismiss) private var dismiss
    @State private var vm = IdentifyMedicineViewModel()
    @State private var showCamera = false
    @State private var cameraImage: UIImage?
    @State private var photoItem: PhotosPickerItem?

    private var medicines: [Medicine] { app.store.current?.prescription.medicines ?? [] }

    var body: some View {
        let lang = app.language
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if medicines.isEmpty {
                        EmptyStateView(symbol: "doc.text.viewfinder",
                                       title: lang.t("Scan your prescription first", "ಮೊದಲು ಚೀಟಿಯನ್ನು ಸ್ಕ್ಯಾನ್ ಮಾಡಿ", "पहले पर्ची स्कैन करें"),
                                       message: lang.t("Then I can tell which strip is which medicine.",
                                                       "ನಂತರ ಯಾವ ಪಟ್ಟಿ ಯಾವ ಔಷಧಿ ಎಂದು ಹೇಳುತ್ತೇನೆ.",
                                                       "फिर मैं बताऊँगा कौन सी पट्टी कौन सी दवा है।"))
                            .card()
                    } else {
                        content(lang)
                    }
                }
                .padding(20)
                .animation(.smooth, value: vm.phase)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle(lang.t("Which medicine is this?", "ಇದು ಯಾವ ಔಷಧಿ?", "यह कौन सी दवा है?"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { speaker.stop(); dismiss() } label: { Image(systemName: "xmark") }.accessibilityLabel("Close")
                }
            }
        }
        .fullScreenCover(isPresented: $showCamera, onDismiss: {
            if let img = cameraImage { cameraImage = nil; Task { await identify(img) } }
        }) {
            CameraPicker { cameraImage = $0 }.ignoresSafeArea()
        }
        .onChange(of: photoItem) { _, item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self), let img = UIImage(data: data) { await identify(img) }
                photoItem = nil
            }
        }
        .onDisappear { speaker.stop() }
    }

    @ViewBuilder
    private func content(_ lang: Language) -> some View {
        switch vm.phase {
        case .idle, .failed:
            VStack(alignment: .leading, spacing: 10) {
                Image(systemName: "pills.circle.fill").font(.system(size: 54)).foregroundStyle(Theme.brand)
                Text(lang.t("Show me the medicine", "ಔಷಧಿಯನ್ನು ತೋರಿಸಿ", "दवा दिखाइए")).font(.largeTitle.bold())
                Text(lang.t("Take a photo of the strip, bottle or box with its name visible.",
                            "ಪಟ್ಟಿ, ಬಾಟಲಿ ಅಥವಾ ಡಬ್ಬದ ಹೆಸರು ಕಾಣುವಂತೆ ಫೋಟೋ ತೆಗೆಯಿರಿ.",
                            "पट्टी, बोतल या डिब्बे का नाम दिखते हुए फोटो लें।"))
                    .font(.body).foregroundStyle(.secondary)
                if vm.phase == .failed {
                    Label(lang.t("Couldn't check. Please try again.", "ಪರೀಕ್ಷಿಸಲು ಆಗಲಿಲ್ಲ. ಮತ್ತೆ ಪ್ರಯತ್ನಿಸಿ.", "जाँच नहीं हो पाई। फिर से कोशिश करें।"),
                          systemImage: "exclamationmark.circle").foregroundStyle(.orange)
                }
            }
            captureButtons(lang)

        case .checking:
            if let photo = vm.photo {
                Image(uiImage: photo).resizable().scaledToFit().frame(maxHeight: 280)
                    .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                    .frame(maxWidth: .infinity)
            }
            HStack(spacing: 12) {
                ProgressView()
                Text(lang.t("Matching with your prescription…", "ನಿಮ್ಮ ಚೀಟಿಯೊಂದಿಗೆ ಹೋಲಿಸುತ್ತಿದ್ದೇವೆ…", "आपकी पर्ची से मिला रहे हैं…")).font(.headline)
            }
            .card()

        case .matched(let index, let match):
            let med = medicines[index]
            let tint = Theme.medicineColor(index)
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 14) {
                    Image(systemName: med.formSymbol).font(.title).foregroundStyle(.white)
                        .frame(width: 64, height: 64)
                        .background(tint.gradient, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    VStack(alignment: .leading, spacing: 3) {
                        Text(lang.t("This is your", "ಇದು ನಿಮ್ಮ", "यह आपकी")).font(.subheadline).foregroundStyle(.secondary)
                        Text(med.name).font(.title2.bold())
                        Text(Theme.medicineColorName(index, lang).capitalized).font(.subheadline.bold()).foregroundStyle(tint)
                    }
                    Spacer(minLength: 0)
                    SpeakButton(text: IdentifyMedicineViewModel.spoken(index, medicines: medicines, lang: lang), id: "identify", tint: tint)
                }
                DoseStrip(medicine: med)
                Chip(text: med.food(lang).text, symbol: med.food(lang).symbol, color: .orange)
            }
            .card()
            .overlay { RoundedRectangle(cornerRadius: Theme.corner, style: .continuous).strokeBorder(tint, lineWidth: 2) }
            source(match)
            captureButtons(lang)

        case .unknown(let match):
            VStack(alignment: .leading, spacing: 12) {
                Image(systemName: "questionmark.diamond.fill").font(.system(size: 44))
                Text(lang.t("Not sure", "ಖಚಿತವಿಲ್ಲ", "पक्का नहीं")).font(.title.bold())
                Text(IdentifyMedicineViewModel.notFound(lang)).font(.title3.weight(.medium))
            }
            .foregroundStyle(.white)
            .padding(22)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.orange.gradient, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
            source(match)
            captureButtons(lang)
        }
    }

    private func captureButtons(_ lang: Language) -> some View {
        VStack(spacing: 12) {
            Button { showCamera = true } label: {
                BigButtonLabel(title: lang.t("Take a photo", "ಫೋಟೋ ತೆಗೆಯಿರಿ", "फोटो लें"), hint: "Camera", symbol: "camera.fill")
            }
            .buttonStyle(PressableStyle())
            .disabled(!UIImagePickerController.isSourceTypeAvailable(.camera))
            PhotosPicker(selection: $photoItem, matching: .images) {
                BigButtonLabel(title: lang.t("Choose a photo", "ಗ್ಯಾಲರಿಯಿಂದ ಆರಿಸಿ", "गैलरी से चुनें"), hint: "Photos",
                               symbol: "photo.on.rectangle.angled", kind: .outlined(Theme.brand))
            }
            .buttonStyle(PressableStyle())
        }
    }

    private func source(_ m: MedicineMatch) -> some View {
        Label("Gemini Decision 1 · \(Int(m.confidence * 100))% sure · \(String(format: "%.1f", Double(m.latencyMs) / 1000)) s",
              systemImage: "sparkles")
            .font(.footnote).foregroundStyle(.secondary)
    }

    private func identify(_ image: UIImage) async {
        speaker.stop()
        await vm.identify(image, medicines: medicines, api: app.api)
        let lang = app.language
        switch vm.phase {
        case .matched(let i, _):
            await speaker.toggle(IdentifyMedicineViewModel.spoken(i, medicines: medicines, lang: lang), id: "identify", lang: lang, api: app.api)
        case .unknown:
            await speaker.toggle(IdentifyMedicineViewModel.notFound(lang), id: "identify", lang: lang, api: app.api)
        default: break
        }
    }
}
