import SwiftUI
import MapKit

/// The closest health centres: Google Places first (government centres badged), Apple Maps as a fallback.
/// Directions open Google Maps for Google results. Call 108 is always on top.
struct NearestHealthCentreView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.openURL) private var openURL
    @StateObject private var locator = LocationProvider()
    @State private var vm = HealthCentresViewModel()
    @State private var camera: MapCameraPosition = .userLocation(fallback: .automatic)

    var body: some View {
        let lang = app.language
        ScrollView {
            VStack(spacing: 16) {
                Button { openURL(URL(string: "tel://108")!) } label: {
                    BigButtonLabel(title: lang.t("Call 108 ambulance", "108 ಆಂಬುಲೆನ್ಸ್‌ಗೆ ಕರೆ ಮಾಡಿ", "108 एम्बुलेंस को कॉल करें"),
                                   hint: "Free emergency ambulance", symbol: "phone.fill", kind: .filled(Theme.danger))
                }
                .buttonStyle(PressableStyle())

                // Google's terms limit showing Places results on a non-Google map, so the map is for Apple results only.
                if vm.source == .apple && !vm.centres.isEmpty {
                    Map(position: $camera) {
                        UserAnnotation()
                        ForEach(vm.centres) { c in
                            Marker(c.name, systemImage: "cross.case.fill", coordinate: c.coordinate).tint(.red)
                        }
                    }
                    .frame(height: 260)
                    .clipShape(RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
                }

                if locator.denied {
                    EmptyStateView(symbol: "location.slash.fill",
                                   title: lang.t("Location is off", "ಸ್ಥಳ ಆಫ್ ಆಗಿದೆ", "लोकेशन बंद है"),
                                   message: lang.t("Turn it on in Settings, or search in Google Maps.",
                                                   "ಸೆಟ್ಟಿಂಗ್ಸ್‌ನಲ್ಲಿ ಆನ್ ಮಾಡಿ, ಅಥವಾ ಗೂಗಲ್ ಮ್ಯಾಪ್ಸ್‌ನಲ್ಲಿ ಹುಡುಕಿ.",
                                                   "सेटिंग्स में चालू करें, या Google Maps में खोजें।"),
                                   actionTitle: lang.t("Open Google Maps", "ಗೂಗಲ್ ಮ್ಯಾಪ್ಸ್ ತೆರೆಯಿರಿ", "Google Maps खोलें")) {
                        openURL(URL(string: "https://www.google.com/maps/search/primary+health+centre")!)
                    }
                    .card()
                } else if vm.isSearching || (vm.centres.isEmpty && locator.location == nil) {
                    HStack(spacing: 12) {
                        ProgressView()
                        Text(lang.t("Finding health centres near you…", "ಹತ್ತಿರದ ಆರೋಗ್ಯ ಕೇಂದ್ರಗಳನ್ನು ಹುಡುಕುತ್ತಿದ್ದೇವೆ…", "पास के स्वास्थ्य केंद्र ढूँढ रहे हैं…"))
                            .font(.headline)
                    }
                    .card()
                }

                ForEach(vm.centres) { c in centreRow(c, lang: lang) }

                if !vm.centres.isEmpty {
                    Text(vm.source == .google ? "Results from Google Maps" : "Results from Apple Maps")
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                }
            }
            .padding(20)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle(lang.t("Health centres", "ಆರೋಗ್ಯ ಕೇಂದ್ರಗಳು", "स्वास्थ्य केंद्र"))
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { locator.request() }
        .onChange(of: locator.location) { _, loc in
            if let loc { Task { await vm.search(near: loc, api: app.api) } }
        }
    }

    private func centreRow(_ c: HealthCentre, lang: Language) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 14) {
                Image(systemName: c.government ? "building.columns.fill" : "cross.case.fill")
                    .font(.title3)
                    .foregroundStyle(.white)
                    .frame(width: 48, height: 48)
                    .background((c.government ? Theme.brand : Color.red).gradient,
                                in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 5) {
                    Text(c.name).font(.headline)
                    HStack(spacing: 6) {
                        if c.government {
                            badge(lang.t("Government · free", "ಸರ್ಕಾರಿ · ಉಚಿತ", "सरकारी · मुफ़्त"), color: Theme.brand)
                        }
                        if let open = c.openNow {
                            badge(open ? lang.t("Open now", "ಈಗ ತೆರೆದಿದೆ", "अभी खुला है") : lang.t("Closed", "ಮುಚ್ಚಿದೆ", "बंद है"),
                                  color: open ? .green : .red)
                        }
                    }
                    HStack(spacing: 10) {
                        Label(c.distanceText, systemImage: "location.fill")
                        if let rating = c.rating { Label(String(format: "%.1f", rating), systemImage: "star.fill") }
                    }
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    if !c.address.isEmpty {
                        Text(c.address).font(.caption).foregroundStyle(.secondary).lineLimit(2)
                    }
                }
                Spacer(minLength: 0)
            }
            HStack(spacing: 10) {
                Button { openURL(c.directionsURL) } label: {
                    Label(lang.t("Directions", "ದಾರಿ", "रास्ता"), systemImage: "arrow.triangle.turn.up.right.circle.fill")
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.borderedProminent)
                .tint(.blue)
                if let phone = c.phoneURL {
                    Button { openURL(phone) } label: {
                        Label(lang.t("Call", "ಕರೆ", "कॉल"), systemImage: "phone.fill").frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.bordered)
                    .tint(.green)
                }
            }
            .font(.subheadline.weight(.semibold))
        }
        .card()
        .accessibilityElement(children: .contain)
    }

    private func badge(_ text: String, color: Color) -> some View {
        Text(text)
            .font(.caption.bold())
            .foregroundStyle(color)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(color.opacity(0.12), in: Capsule())
    }
}
