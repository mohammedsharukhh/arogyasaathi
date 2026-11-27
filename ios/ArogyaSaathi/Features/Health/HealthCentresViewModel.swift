import CoreLocation
import Observation

/// Google Places first (better coverage of Indian PHCs); Apple MapKit if Google is unreachable.
@MainActor @Observable
final class HealthCentresViewModel {
    enum Source { case google, apple }

    private(set) var centres: [HealthCentre] = []
    private(set) var source: Source = .google
    private(set) var isSearching = false

    func search(near location: CLLocation, api: API) async {
        guard centres.isEmpty, !isSearching else { return }
        isSearching = true
        defer { isSearching = false }
        if let google = try? await api.nearbyCentres(lat: location.coordinate.latitude, lng: location.coordinate.longitude),
           !google.isEmpty {
            source = .google
            centres = google
        } else {
            source = .apple
            centres = await HealthCentreSearch.nearest(to: location)
        }
    }
}
