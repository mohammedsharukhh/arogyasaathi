//  ArogyaSaathi.swift
//  Models, API client, camera picker and nearest health centre map.
//  The main screen, speaker and view model live in PrescriptionScreen.swift.

import SwiftUI
import PhotosUI
import AVFoundation
import MapKit
import CoreLocation

// MARK: - Config

enum Config {
    // Your Mac's Wi-Fi IP (run `ipconfig getifaddr en0` on the Mac).
    // Start the server with: uvicorn main:app --reload --host 0.0.0.0 --port 8000
    static let baseURL = URL(string: "https://arogyasaathi-api-187601033121.asia-south1.run.app")!   // Cloud Run (laptop fallback: http://<Mac IP>:8000)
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

    func checkSymptoms(_ text: String, lang: Language) async throws -> SymptomCheck {
        // shortcut: one demo household for the hackathon; replace with the patient's household id once there are accounts.
        let req = multipart("check-symptoms", fields: ["symptoms": text, "lang": lang.rawValue, "household": "demo-lakshmamma"])
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        return try decoder.decode(SymptomCheck.self, from: try await send(req))
    }

    func teachBack(audio: Data, mime: String, medicines: [Medicine], lang: Language) async throws -> TeachBackResult {
        let meds = medicines.map { ["name": $0.name, "times": $0.times, "with_food": $0.withFood] as [String: Any] }
        let json = String(data: try JSONSerialization.data(withJSONObject: meds), encoding: .utf8) ?? "[]"
        let req = multipart("teach-back", fields: ["medicines": json, "lang": lang.rawValue], file: ("audio", audio, mime))
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        return try decoder.decode(TeachBackResult.self, from: try await send(req))
    }
}

/// Answer of /teach-back: did the patient say each medicine's timing right (Gemini Decision 1).
struct TeachBackResult: Codable {
    struct Item: Codable { let index: Int; let understood: Bool; let probability: Double }
    let heardSpeech: Bool
    let medicines: [Item]
    let understoodCount: Int
    let total: Int
    let latencyMs: Int
}

/// Answer of /check-symptoms (Gemini Decision 1 + safety word list).
struct SymptomCheck: Codable {
    let risk: String            // "high" | "medium" | "low"
    let confidence: Double
    let adviceLocal: String
    let alertSent: Bool
    let decidedBy: String       // "gemini-decision-1" | "keywords" | "offline"
    let latencyMs: Int
}

private extension Data {
    mutating func append(_ s: String) { append(s.data(using: .utf8)!) }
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
