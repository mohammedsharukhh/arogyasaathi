//  ArogyaSaathi.swift
//  Drop this one file into a new SwiftUI app (iOS 17+). It contains:
//  models, API client, speaker, view model, camera picker and the main screen.
//  In your App struct, use:  WindowGroup { PrescriptionScreen() }

import SwiftUI
import PhotosUI
import AVFoundation
import MapKit
import CoreLocation

// MARK: - Config

enum Config {
    // Your Mac's Wi-Fi IP (run `ipconfig getifaddr en0` on the Mac).
    // Start the server with: uvicorn main:app --reload --host 0.0.0.0 --port 8000
    static let baseURL = URL(string: "http://192.168.1.5:8000")!
}

// MARK: - Models (match main.py)

struct Medicine: Codable, Identifiable {
    var id: String { name + times.joined() }
    let name: String
    let purpose: String
    let dose: String
    let times: [String]
    let withFood: String
    let durationDays: Int?
    let explanationLocal: String

    var foodText: String {
        switch withFood {
        case "before": return "Before food"
        case "after":  return "After food"
        case "any":    return "With or without food"
        default:       return "Food timing not clear"
        }
    }
}

struct Prescription: Codable {
    let medicines: [Medicine]
    let unclearItems: [String]
    let warning: String
}

enum Language: String, CaseIterable, Identifiable {
    case kannada = "Kannada", hindi = "Hindi"
    var id: String { rawValue }
    var voiceCode: String { self == .kannada ? "kn-IN" : "hi-IN" }
    var label: String { self == .kannada ? "ಕನ್ನಡ" : "हिंदी" }
}

// MARK: - API client

struct API {
    private func multipart(_ path: String, fields: [String: String],
                           file: (name: String, data: Data, mime: String)? = nil) -> URLRequest {
        var req = URLRequest(url: Config.baseURL.appendingPathComponent(path))
        req.httpMethod = "POST"
        req.timeoutInterval = 90
        let boundary = UUID().uuidString
        req.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        var body = Data()
        for (key, value) in fields {
            body.append("--\(boundary)\r\nContent-Disposition: form-data; name=\"\(key)\"\r\n\r\n\(value)\r\n")
        }
        if let file {
            body.append("--\(boundary)\r\nContent-Disposition: form-data; name=\"\(file.name)\"; filename=\"rx.jpg\"\r\nContent-Type: \(file.mime)\r\n\r\n")
            body.append(file.data)
            body.append("\r\n")
        }
        body.append("--\(boundary)--\r\n")
        req.httpBody = body
        return req
    }

    private func send(_ req: URLRequest) async throws -> Data {
        let (data, resp) = try await URLSession.shared.data(for: req)
        guard let http = resp as? HTTPURLResponse, http.statusCode == 200 else {
            let msg = String(data: data, encoding: .utf8) ?? "Unknown error"
            throw NSError(domain: "API", code: (resp as? HTTPURLResponse)?.statusCode ?? 0,
                          userInfo: [NSLocalizedDescriptionKey: msg])
        }
        return data
    }

    func readPrescription(jpeg: Data, lang: Language) async throws -> Prescription {
        let req = multipart("read-prescription", fields: ["lang": lang.rawValue],
                            file: ("image", jpeg, "image/jpeg"))
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        return try decoder.decode(Prescription.self, from: try await send(req))
    }

    func speak(_ text: String, lang: Language) async throws -> Data {
        try await send(multipart("speak", fields: ["text": text, "lang": lang.rawValue]))
    }
}

private extension Data {
    mutating func append(_ s: String) { append(s.data(using: .utf8)!) }
}

// MARK: - Speaker (on-device voice first, Gemini TTS from the server as fallback)

@MainActor
final class Speaker: ObservableObject {
    @Published var isSpeaking = false
    private let synth = AVSpeechSynthesizer()
    private var player: AVAudioPlayer?

    init() {
        // Play even when the phone is on silent.
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio)
        try? AVAudioSession.sharedInstance().setActive(true)
    }

    func speak(_ text: String, lang: Language, api: API) async {
        stop()
        isSpeaking = true
        if let voice = AVSpeechSynthesisVoice(language: lang.voiceCode) {
            let u = AVSpeechUtterance(string: text)
            u.voice = voice
            u.rate = 0.42
            synth.speak(u)
            isSpeaking = false
            return
        }
        // No on-device voice (common for Kannada): ask the server.
        do {
            let wav = try await api.speak(text, lang: lang)
            player = try AVAudioPlayer(data: wav)
            player?.play()
        } catch {
            print("Speak failed: \(error.localizedDescription)")
        }
        isSpeaking = false
    }

    func stop() {
        synth.stopSpeaking(at: .immediate)
        player?.stop()
    }
}

// MARK: - View model

@MainActor
final class PrescriptionViewModel: ObservableObject {
    @Published var image: UIImage?
    @Published var result: Prescription?
    @Published var isLoading = false
    @Published var errorText: String?
    @Published var language: Language = .kannada

    let api = API()

    func analyse(_ img: UIImage) async {
        image = img
        result = nil
        errorText = nil
        isLoading = true
        defer { isLoading = false }
        guard let jpeg = img.resized(maxSide: 1600).jpegData(compressionQuality: 0.6) else {
            errorText = "Could not read this image."
            return
        }
        do {
            result = try await api.readPrescription(jpeg: jpeg, lang: language)
        } catch {
            errorText = error.localizedDescription
        }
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

// MARK: - Camera picker

struct CameraPicker: UIViewControllerRepresentable {
    var onImage: (UIImage) -> Void
    @Environment(\.dismiss) private var dismiss

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        return picker
    }
    func updateUIViewController(_ vc: UIImagePickerController, context: Context) {}
    func makeCoordinator() -> Coordinator { Coordinator(self) }

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: CameraPicker
        init(_ parent: CameraPicker) { self.parent = parent }
        func imagePickerController(_ picker: UIImagePickerController,
                                   didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let img = info[.originalImage] as? UIImage { parent.onImage(img) }
            parent.dismiss()
        }
        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { parent.dismiss() }
    }
}

// MARK: - Nearest health centre (Apple MapKit: free, no API key)
// Info.plist needs: NSLocationWhenInUseUsageDescription = "To find the nearest health centre"

@MainActor
final class LocationProvider: NSObject, ObservableObject, CLLocationManagerDelegate {
    @Published var location: CLLocation?
    @Published var denied = false
    private let manager = CLLocationManager()

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
    }

    func request() {
        manager.requestWhenInUseAuthorization()
        manager.requestLocation()
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        let last = locations.last
        Task { @MainActor in self.location = last }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        print("Location error: \(error.localizedDescription)")
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        Task { @MainActor in
            self.denied = (status == .denied || status == .restricted)
            if status == .authorizedWhenInUse || status == .authorizedAlways {
                self.manager.requestLocation()
            }
        }
    }
}

struct HealthCentre: Identifiable {
    let id = UUID()
    let item: MKMapItem
    let distance: CLLocationDistance   // metres

    var name: String { item.name ?? "Health centre" }
    var coordinate: CLLocationCoordinate2D { item.placemark.coordinate }
    var distanceText: String {
        distance < 1000 ? "\(Int(distance)) m away" : String(format: "%.1f km away", distance / 1000)
    }
}

enum HealthCentreSearch {
    /// Searches government centres first, then any hospital, and returns the 5 closest.
    static func nearest(to location: CLLocation) async -> [HealthCentre] {
        let queries = ["primary health centre", "community health centre", "government hospital", "hospital"]
        var found: [String: HealthCentre] = [:]
        for query in queries {
            let request = MKLocalSearch.Request()
            request.naturalLanguageQuery = query
            request.region = MKCoordinateRegion(center: location.coordinate,
                                                latitudinalMeters: 25_000, longitudinalMeters: 25_000)
            request.resultTypes = .pointOfInterest
            guard let response = try? await MKLocalSearch(request: request).start() else { continue }
            for item in response.mapItems {
                let coord = item.placemark.coordinate
                let place = CLLocation(latitude: coord.latitude, longitude: coord.longitude)
                let key = (item.name ?? "") + "\(Int(coord.latitude * 1000))\(Int(coord.longitude * 1000))"
                if found[key] == nil {
                    found[key] = HealthCentre(item: item, distance: place.distance(from: location))
                }
            }
            if found.count >= 5 { break }   // enough results, stop early
        }
        return Array(found.values.sorted { $0.distance < $1.distance }.prefix(5))
    }
}

struct NearestHealthCentreView: View {
    @StateObject private var locator = LocationProvider()
    @State private var centres: [HealthCentre] = []
    @State private var isSearching = false
    @State private var camera: MapCameraPosition = .userLocation(fallback: .automatic)
    @Environment(\.openURL) private var openURL

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Map(position: $camera) {
                    UserAnnotation()
                    ForEach(centres) { c in
                        Marker(c.name, systemImage: "cross.case.fill", coordinate: c.coordinate)
                            .tint(.red)
                    }
                }
                .frame(height: 260)

                List {
                    Section {
                        Button {
                            openURL(URL(string: "tel://108")!)
                        } label: {
                            Label("Call ambulance (108)", systemImage: "phone.fill")
                                .font(.headline).foregroundStyle(.red)
                        }
                    }

                    if locator.denied {
                        Section {
                            Text("Location is off. Turn it on in Settings, or search in Apple Maps.")
                            Button("Search in Apple Maps") {
                                openURL(URL(string: "maps://?q=primary%20health%20centre")!)
                            }
                        }
                    } else if isSearching || (centres.isEmpty && locator.location == nil) {
                        HStack { ProgressView(); Text("Finding health centres near you…") }
                    } else if centres.isEmpty {
                        Button("No results nearby. Search in Apple Maps") {
                            openURL(URL(string: "maps://?q=hospital")!)
                        }
                    }

                    ForEach(centres) { c in
                        VStack(alignment: .leading, spacing: 6) {
                            Text(c.name).font(.headline)
                            Text(c.distanceText).font(.subheadline).foregroundStyle(.secondary)
                            HStack {
                                Button {
                                    c.item.openInMaps(launchOptions: [
                                        MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeDriving
                                    ])
                                } label: {
                                    Label("Directions", systemImage: "arrow.triangle.turn.up.right.circle.fill")
                                }
                                .buttonStyle(.borderedProminent)

                                if let phone = c.item.phoneNumber,
                                   let url = URL(string: "tel://" + phone.filter { $0.isNumber || $0 == "+" }) {
                                    Button {
                                        openURL(url)
                                    } label: {
                                        Label("Call", systemImage: "phone.fill")
                                    }
                                    .buttonStyle(.bordered)
                                }
                            }
                            .font(.subheadline)
                        }
                        .padding(.vertical, 4)
                    }
                }
            }
            .navigationTitle("Nearest health centre")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear { locator.request() }
            .onChange(of: locator.location) { _, loc in
                guard let loc, centres.isEmpty, !isSearching else { return }
                Task {
                    isSearching = true
                    centres = await HealthCentreSearch.nearest(to: loc)
                    isSearching = false
                }
            }
        }
    }
}

// MARK: - Main screen

struct PrescriptionScreen: View {
    @StateObject private var vm = PrescriptionViewModel()
    @StateObject private var speaker = Speaker()
    @State private var photoItem: PhotosPickerItem?
    @State private var showCamera = false
    @State private var showHealthCentres = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Picker("Language", selection: $vm.language) {
                        ForEach(Language.allCases) { Text($0.label).tag($0) }
                    }
                    .pickerStyle(.segmented)

                    HStack(spacing: 12) {
                        Button {
                            showCamera = true
                        } label: {
                            Label("Take photo", systemImage: "camera.fill").frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(!UIImagePickerController.isSourceTypeAvailable(.camera))

                        PhotosPicker(selection: $photoItem, matching: .images) {
                            Label("Choose photo", systemImage: "photo").frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                    }
                    .controlSize(.large)

                    if let img = vm.image {
                        Image(uiImage: img)
                            .resizable().scaledToFit()
                            .frame(maxHeight: 220)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                    }

                    if vm.isLoading {
                        HStack { ProgressView(); Text("Reading your prescription…") }
                    }

                    if let err = vm.errorText {
                        Text(err).foregroundStyle(.red).font(.callout)
                    }

                    if let rx = vm.result { resultView(rx) }
                }
                .padding()
            }
            .navigationTitle("ArogyaSaathi")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showHealthCentres = true
                    } label: {
                        Label("Nearest health centre", systemImage: "cross.case.fill")
                    }
                    .tint(.red)
                }
            }
            .sheet(isPresented: $showHealthCentres) {
                NearestHealthCentreView()
            }
            .sheet(isPresented: $showCamera) {
                CameraPicker { img in Task { await vm.analyse(img) } }.ignoresSafeArea()
            }
            .onChange(of: photoItem) { _, item in
                Task {
                    if let data = try? await item?.loadTransferable(type: Data.self),
                       let img = UIImage(data: data) {
                        await vm.analyse(img)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func resultView(_ rx: Prescription) -> some View {
        if !rx.medicines.isEmpty {
            Button {
                let all = rx.medicines.map(\.explanationLocal).joined(separator: " ")
                Task { await speaker.speak(all, lang: vm.language, api: vm.api) }
            } label: {
                Label(speaker.isSpeaking ? "Loading voice…" : "Read all aloud",
                      systemImage: "speaker.wave.2.fill")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(.green)
            .controlSize(.large)
        }

        ForEach(rx.medicines) { med in
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(med.name).font(.headline)
                    Spacer()
                    Button {
                        Task { await speaker.speak(med.explanationLocal, lang: vm.language, api: vm.api) }
                    } label: {
                        Image(systemName: "speaker.wave.2.circle.fill").font(.title)
                    }
                }
                Text(med.purpose).font(.subheadline).foregroundStyle(.secondary)
                Text(med.explanationLocal).font(.body)
                HStack(spacing: 12) {
                    Label(med.times.joined(separator: ", "), systemImage: "clock")
                    Label(med.foodText, systemImage: "fork.knife")
                    if let d = med.durationDays { Label("\(d) days", systemImage: "calendar") }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 12))
        }

        if !rx.unclearItems.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                Label("Please confirm with your doctor or pharmacist", systemImage: "exclamationmark.triangle.fill")
                    .font(.headline).foregroundStyle(.orange)
                ForEach(rx.unclearItems, id: \.self) { Text("• \($0)").font(.callout) }
            }
            .padding()
            .background(Color.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
        }

        if !rx.warning.isEmpty {
            Text(rx.warning).font(.footnote).foregroundStyle(.secondary)
        }
    }
}
