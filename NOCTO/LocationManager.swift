import Foundation
import CoreLocation
import Combine

@MainActor
final class LocationManager: NSObject, ObservableObject {
    @Published private(set) var authorizationStatus: CLAuthorizationStatus = .notDetermined
    @Published private var sample: CLLocation?
    private static let lifetime: TimeInterval = 300
    private let manager: CLLocationManager
    private var inBackground = false
    private var earliestSampleDate = Date.distantPast
    private var expiration: Task<Void, Never>?

    var lastKnownLocation: CLLocationCoordinate2D? {
        guard isAuthorized, let sample, Self.isFresh(sample) else { return nil }
        return sample.coordinate
    }

    private var isAuthorized: Bool {
        manager.authorizationStatus == .authorizedWhenInUse || manager.authorizationStatus == .authorizedAlways
    }

    init(manager: CLLocationManager = CLLocationManager()) {
        self.manager = manager
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
        authorizationStatus = manager.authorizationStatus
    }

    func requestAccess() {
        if manager.authorizationStatus == .notDetermined {
            manager.requestWhenInUseAuthorization()
        } else {
            refreshAuthorization()
        }
    }

    func enterBackground() {
        inBackground = true
        clearLocation()
    }

    func enterForeground() {
        if inBackground { earliestSampleDate = Date() }
        inBackground = false
        refreshAuthorization()
    }

    private func refreshAuthorization() {
        let previous = authorizationStatus
        authorizationStatus = manager.authorizationStatus
        if isAuthorized && previous != .authorizedWhenInUse && previous != .authorizedAlways {
            earliestSampleDate = Date()
        }
        if isAuthorized && !inBackground {
            if let sample, !Self.isFresh(sample) { clearLocation() }
            manager.requestLocation()
        } else {
            clearLocation()
        }
    }

    private func clearLocation() {
        expiration?.cancel()
        expiration = nil
        sample = nil
    }

    static func isFresh(_ location: CLLocation, at now: Date = Date()) -> Bool {
        let age = now.timeIntervalSince(location.timestamp)
        return age >= 0 && age < lifetime && location.horizontalAccuracy >= 0 &&
            CLLocationCoordinate2DIsValid(location.coordinate)
    }

    func receive(_ location: CLLocation) {
        guard !inBackground, isAuthorized, location.timestamp >= earliestSampleDate, Self.isFresh(location) else { return }
        if let sample, sample.timestamp > location.timestamp { return }
        expiration?.cancel()
        sample = location
        let remaining = Self.lifetime + location.timestamp.timeIntervalSinceNow
        expiration = Task { [weak self] in
            try? await Task.sleep(for: .seconds(max(0, remaining)))
            guard !Task.isCancelled else { return }
            self?.clearLocation()
        }
    }
}

extension LocationManager: CLLocationManagerDelegate {
    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        Task { @MainActor in refreshAuthorization() }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let latest = locations.last else { return }
        Task { @MainActor in receive(latest) }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        if (error as? CLError)?.code == .denied {
            Task { @MainActor in clearLocation() }
        }
    }
}
