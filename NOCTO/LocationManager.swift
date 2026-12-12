import Foundation
import CoreLocation
import Combine

@MainActor
final class LocationManager: NSObject, ObservableObject {
    @Published private(set) var authorizationStatus: CLAuthorizationStatus = .notDetermined
    @Published private(set) var lastKnownLocation: CLLocationCoordinate2D?

    private let manager = CLLocationManager()
    private var hasRequestedAccess = false
    private var hasRequestedLocationForCurrentAuthorization = false

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
        authorizationStatus = manager.authorizationStatus
    }

    func requestAccess() {
        guard !hasRequestedAccess else { return }
        hasRequestedAccess = true
        refreshAuthorization()
        if authorizationStatus == .notDetermined {
            manager.requestWhenInUseAuthorization()
        }
    }

    private func refreshAuthorization() {
        authorizationStatus = manager.authorizationStatus
        switch authorizationStatus {
        case .authorizedWhenInUse, .authorizedAlways:
            guard hasRequestedAccess, !hasRequestedLocationForCurrentAuthorization else { return }
            hasRequestedLocationForCurrentAuthorization = true
            manager.requestLocation()
        default:
            hasRequestedLocationForCurrentAuthorization = false
            lastKnownLocation = nil
        }
    }
}

extension LocationManager: CLLocationManagerDelegate {
    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        Task { @MainActor in
            refreshAuthorization()
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let latest = locations.last,
              latest.horizontalAccuracy >= 0,
              abs(latest.timestamp.timeIntervalSinceNow) <= 5 * 60,
              CLLocationCoordinate2DIsValid(latest.coordinate)
        else { return }
        let location = latest.coordinate
        Task { @MainActor in
            guard authorizationStatus == .authorizedWhenInUse || authorizationStatus == .authorizedAlways else { return }
            lastKnownLocation = location
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        _ = error
    }
}
