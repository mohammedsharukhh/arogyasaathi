import CoreLocation
import MapKit

/// One-shot "where am I" for finding the nearest health centre.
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

/// A place to get treated, from Google Places (via our backend) or Apple MapKit as a fallback.
struct HealthCentre: Identifiable, Decodable {
    let name: String
    let address: String
    let lat: Double
    let lng: Double
    let phone: String?
    let openNow: Bool?
    let mapsUrl: String?        // Google Maps link (Google results only)
    let rating: Double?
    let government: Bool        // PHC / CHC / government hospital: free care
    let distanceM: Int

    var id: String { "\(name)|\(lat)|\(lng)" }
    var coordinate: CLLocationCoordinate2D { CLLocationCoordinate2D(latitude: lat, longitude: lng) }
    var distanceText: String {
        distanceM < 1000 ? "\(distanceM) m" : String(format: "%.1f km", Double(distanceM) / 1000)
    }
    /// Google Maps for Google results, Apple Maps otherwise.
    var directionsURL: URL {
        mapsUrl.flatMap(URL.init(string:)) ?? URL(string: "maps://?daddr=\(lat),\(lng)&dirflg=d")!
    }
    var phoneURL: URL? { phone.flatMap { URL(string: "tel://" + $0.filter { $0.isNumber || $0 == "+" }) } }
}

/// Apple MapKit fallback (free, no key) when Google Places is unreachable. Government centres first, 5 closest.
enum HealthCentreSearch {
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
                let c = item.placemark.coordinate
                let name = item.name ?? "Health centre"
                let centre = HealthCentre(
                    name: name, address: item.placemark.title ?? "", lat: c.latitude, lng: c.longitude,
                    phone: item.phoneNumber, openNow: nil, mapsUrl: nil, rating: nil,
                    government: ["primary health", "phc", "community health", "government", "govt", "district hospital"]
                        .contains { name.lowercased().contains($0) },
                    distanceM: Int(CLLocation(latitude: c.latitude, longitude: c.longitude).distance(from: location)))
                found[centre.id] = found[centre.id] ?? centre
            }
            if found.count >= 5 { break }
        }
        return Array(found.values.sorted { $0.distanceM < $1.distanceM }.prefix(5))
    }
}
