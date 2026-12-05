import CoreLocation
import SwiftUI
import XCTest
@testable import NOCTO

@MainActor
final class ScreenSnapshotTests: SnapshotTestCase {
    func testHomeView_snapshot() {
        let favorites = VisualFixtures.favoritesManager(favoriteIDs: [VisualFixtures.venueIDs[0]])
        let view = HomeView(venues: VisualFixtures.venues, favorites: favorites)
        assertSnapshot(of: view, named: "home_view", viewport: .iPhone16Pro)
    }

    func testNightPulseView_snapshot() {
        let view = NightPulseView(snapshot: VisualFixtures.snapshot())
        assertSnapshot(of: view, named: "night_pulse_view", viewport: .iPhone16Pro)
    }

    func testProfileView_snapshot() {
        let favorites = VisualFixtures.favoritesManager(
            favoriteIDs: [VisualFixtures.venueIDs[0], VisualFixtures.venueIDs[1]]
        )
        let snapshot = VisualFixtures.snapshot()

        let view = ProfileView(
            favoritesCount: 2,
            snapshot: snapshot,
            venues: VisualFixtures.venues,
            favorites: favorites
        )

        assertSnapshot(of: view, named: "profile_view", viewport: .iPhone16Pro)
    }
}

extension ScreenSnapshotTests {
    func testLocationSampleLifetimeAndCoordinates() {
        let now = Date()
        func sample(_ age: TimeInterval, latitude: Double = 42, accuracy: Double = 100) -> CLLocation {
            CLLocation(coordinate: .init(latitude: latitude, longitude: 23), altitude: 0,
                       horizontalAccuracy: accuracy, verticalAccuracy: 10, timestamp: now.addingTimeInterval(-age))
        }
        XCTAssertTrue(LocationManager.isFresh(sample(299), at: now))
        XCTAssertFalse(LocationManager.isFresh(sample(300), at: now))
        XCTAssertFalse(LocationManager.isFresh(sample(-1), at: now))
        XCTAssertFalse(LocationManager.isFresh(sample(0, latitude: 100), at: now))
        XCTAssertFalse(LocationManager.isFresh(sample(0, accuracy: -1), at: now))
    }

    func testFavoritePreferenceRoundTrip() throws {
        let suite = "NOCTO.audit." + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let id = UUID()
        let key = "com.nocto.favoriteVenueIDs"
        defaults.set([id.uuidString, "invalid", id.uuidString], forKey: key)
        let manager = FavoritesManager(defaults: defaults)
        XCTAssertEqual(manager.favoriteIDs, [id])
        manager.toggle(id)
        XCTAssertEqual(defaults.stringArray(forKey: key), [])
        manager.toggle(id)
        XCTAssertEqual(FavoritesManager(defaults: defaults).favoriteIDs, [id])
    }
}

private final class TestLocationProvider: CLLocationManager {
    var testStatus: CLAuthorizationStatus = .authorizedWhenInUse
    override var authorizationStatus: CLAuthorizationStatus { testStatus }
    override func requestLocation() {}
}

extension ScreenSnapshotTests {
    func testRegrantAndForegroundRequireNewLocation() {
        let provider = TestLocationProvider()
        let model = LocationManager(manager: provider)
        let location = CLLocation(coordinate: .init(latitude: 42, longitude: 23), altitude: 0,
                                  horizontalAccuracy: 10, verticalAccuracy: 0, timestamp: Date())
        model.receive(location)
        XCTAssertEqual(model.lastKnownLocation?.latitude, 42)
        provider.testStatus = .denied
        model.enterForeground()
        XCTAssertNil(model.lastKnownLocation)
        provider.testStatus = .authorizedWhenInUse
        model.enterForeground()
        XCTAssertNil(model.lastKnownLocation)
        model.receive(location)
        XCTAssertNil(model.lastKnownLocation)
        let current = CLLocation(coordinate: location.coordinate, altitude: 0, horizontalAccuracy: 10,
                                 verticalAccuracy: 0, timestamp: Date())
        model.receive(current)
        XCTAssertEqual(model.lastKnownLocation?.latitude, 42)
        model.enterBackground()
        model.receive(location)
        model.enterForeground()
        model.receive(current)
        XCTAssertNil(model.lastKnownLocation)
    }
}
