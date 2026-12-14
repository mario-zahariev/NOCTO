import Foundation
import CoreLocation
import Combine

@MainActor
final class LocationManager: NSObject, ObservableObject {
    @Published private(set) var authorizationStatus: CLAuthorizationStatus
    @Published private(set) var wantsNearby = false
    @Published private(set) var notice: String?
    @Published private(set) var sample: CLLocation?

    private static let lifetime: TimeInterval = 300
    private let manager: CLLocationManager
    private var inBackground = false
    private var inFlight = false
    private var earliestSampleDate = Date.distantPast
    private var expiration: Task<Void, Never>?
    private var timeout: Task<Void, Never>?

    var lastKnownLocation: CLLocationCoordinate2D? {
        guard wantsNearby, isAuthorized, let sample, Self.isFresh(sample) else { return nil }
        return sample.coordinate
    }

    private var isAuthorized: Bool {
        manager.authorizationStatus == .authorizedWhenInUse || manager.authorizationStatus == .authorizedAlways
    }

    init(manager: CLLocationManager = CLLocationManager()) {
        self.manager = manager
        authorizationStatus = manager.authorizationStatus
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
    }

    func requestAccess() {
        guard !inBackground, !wantsNearby else { return }
        wantsNearby = true
        earliestSampleDate = Date()
        notice = nil
        if manager.authorizationStatus == .notDetermined {
            manager.requestWhenInUseAuthorization()
        } else {
            refreshAuthorization()
        }
    }

    func useEditorialOrder() {
        wantsNearby = false
        notice = nil
        clearLocation()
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
        guard wantsNearby, !inBackground else { return }
        guard isAuthorized else {
            if authorizationStatus != .notDetermined {
                useEditorialOrder()
                notice = "Локацията е изключена. Можеш да я разрешиш от Настройки."
            }
            return
        }
        if previous != .authorizedWhenInUse && previous != .authorizedAlways {
            earliestSampleDate = Date()
        }
        guard !inFlight, lastKnownLocation == nil else { return }
        clearLocation()
        inFlight = true
        // The first callback can contain a cached fix from before authorization.
        // Listen only until one valid fix arrives or the 15-second deadline expires.
        manager.startUpdatingLocation()
        timeout = Task { [weak self] in
            try? await Task.sleep(for: .seconds(15))
            guard !Task.isCancelled else { return }
            self?.requestFailed()
        }
    }

    private func clearLocation() {
        if inFlight { manager.stopUpdatingLocation() }
        inFlight = false
        timeout?.cancel()
        timeout = nil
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
        guard inFlight, wantsNearby, !inBackground, isAuthorized else { return }
        guard location.timestamp >= earliestSampleDate, Self.isFresh(location) else { return }
        manager.stopUpdatingLocation()
        inFlight = false
        timeout?.cancel()
        timeout = nil
        expiration?.cancel()
        sample = location
        let remaining = Self.lifetime + location.timestamp.timeIntervalSinceNow
        expiration = Task { [weak self] in
            try? await Task.sleep(for: .seconds(max(0, remaining)))
            guard !Task.isCancelled else { return }
            self?.useEditorialOrder()
        }
    }

    func requestFailed() {
        guard inFlight else { return }
        useEditorialOrder()
        notice = "Позицията е недостъпна. Показваме редакторския ред. Опитай отново с „Наблизо“."
    }
}

extension LocationManager: CLLocationManagerDelegate {
    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        Task { @MainActor in refreshAuthorization() }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        let latest = locations.last
        Task { @MainActor in
            guard let latest else {
                requestFailed()
                return
            }
            receive(latest)
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        // A temporary inability to determine location can resolve before the deadline.
        guard (error as? CLError)?.code != .locationUnknown else { return }
        Task { @MainActor in requestFailed() }
    }
}
