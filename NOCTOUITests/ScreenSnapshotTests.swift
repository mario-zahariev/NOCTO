import CoreLocation
import SwiftUI
import XCTest
@testable import NOCTO

@MainActor
final class ScreenSnapshotTests: SnapshotTestCase {
    func testHomeView_snapshot() throws {
        let suiteName = "NOCTOUITests.FavoritesReload.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let venueID = VisualFixtures.venueIDs[0]
        let retiredID = try XCTUnwrap(UUID(uuidString: "F5E4C3B2-A1D0-4F2E-8C7B-1A2B3C4D5E6F"))
        let initialFavorites = FavoritesManager(defaults: defaults)
        initialFavorites.toggle(venueID)
        initialFavorites.toggle(retiredID)

        // Keep the retired identifier on disk, but never count it as a displayed place.
        let favorites = FavoritesManager(defaults: defaults)
        XCTAssertEqual(favorites.favoriteIDs, [venueID, retiredID])
        XCTAssertEqual(favorites.favoriteVenues(in: VisualFixtures.venues).map(\.id), [venueID])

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

    func testUpgradeFromOriginalCatalogueAndExplicitErasure() async throws {
        let suite = "NOCTO.upgrade." + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let previous = [
            "A8E1F9E4-3C2A-4F3E-9B7D-123456789ABC",
            "F5E4C3B2-A1D0-4F2E-8C7B-1A2B3C4D5E6F",
            "7C6B5A49-3817-46F5-A4B3-2C1D0E9F8A7B",
            "19F2A3B4-C5D6-47E8-91A2-B3C4D5E6F708",
            "A1B2C3D4-E5F6-4789-A0B1-C2D3E4F5A607",
            "B0A9C8D7-E6F5-4321-9A8B-7C6D5E4F3A21",
            "C1D2E3F4-A5B6-4789-90AB-CDEF12345678",
            "D9E8F7A6-B5C4-4321-ABCD-EF0123456789",
            "E7F6A5B4-C3D2-4E1F-9A8B-0C1D2E3F4A5B",
            "F1E2D3C4-B5A6-4789-90AB-C1D2E3F4A5B6",
            "0A1B2C3D-4E5F-4678-9ABC-DEF012345678",
            "1234ABCD-5678-4EF0-9ABC-DEF123456789"
        ]
        let key = "com.nocto.favoriteVenueIDs"
        defaults.set(previous, forKey: key)
        let favorites = FavoritesManager(defaults: defaults)
        let venues = try await VenueRepository().loadVenues()
        XCTAssertEqual(venues.count, 50)
        XCTAssertEqual(favorites.favoriteVenues(in: venues).count, 6)
        XCTAssertEqual(favorites.favoriteIDs.count, 12)
        XCTAssertEqual(defaults.stringArray(forKey: key), previous)
        favorites.removeAll()
        XCTAssertNil(defaults.object(forKey: key))
        XCTAssertTrue(FavoritesManager(defaults: defaults).favoriteIDs.isEmpty)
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
    private(set) var requests = 0
    private(set) var stops = 0
    override func startUpdatingLocation() { requests += 1 }
    override func stopUpdatingLocation() { stops += 1 }
}

extension ScreenSnapshotTests {
    func testLocationIsOptInAndSingleFlight() {
        let provider = TestLocationProvider()
        let model = LocationManager(manager: provider)
        model.enterForeground()
        XCTAssertEqual(provider.requests, 0)
        model.requestAccess()
        model.enterForeground()
        model.requestAccess()
        XCTAssertEqual(provider.requests, 1)
        model.requestFailed()
        XCTAssertNil(model.lastKnownLocation)
        XCTAssertFalse(model.wantsNearby)
        model.requestAccess()
        XCTAssertEqual(provider.requests, 2)
        model.useEditorialOrder()
        model.receive(CLLocation(latitude: 42, longitude: 23))
        XCTAssertNil(model.lastKnownLocation)
    }

    func testCachedUpdateCannotConsumeTheSingleFreshFix() {
        let provider = TestLocationProvider()
        let model = LocationManager(manager: provider)
        model.requestAccess()
        let stale = CLLocation(coordinate: .init(latitude: 42, longitude: 23), altitude: 0,
                               horizontalAccuracy: 10, verticalAccuracy: 0, timestamp: Date().addingTimeInterval(-30))
        model.receive(stale)
        XCTAssertNil(model.lastKnownLocation)
        XCTAssertEqual(provider.requests, 1)
        XCTAssertEqual(provider.stops, 0)
        model.receive(CLLocation(coordinate: .init(latitude: 42.6, longitude: 23.3), altitude: 0,
                                 horizontalAccuracy: 10, verticalAccuracy: 0, timestamp: Date()))
        XCTAssertEqual(provider.stops, 1)
        XCTAssertEqual(model.lastKnownLocation?.latitude, 42.6)
        model.receive(CLLocation(coordinate: .init(latitude: 42.7, longitude: 23.3), altitude: 0,
                                 horizontalAccuracy: 10, verticalAccuracy: 0, timestamp: Date()))
        XCTAssertEqual(model.lastKnownLocation?.latitude, 42.6)
        model.enterBackground()
        XCTAssertNil(model.lastKnownLocation)
        model.enterForeground()
        model.enterBackground()
        XCTAssertEqual(provider.requests, 2)
        XCTAssertEqual(provider.stops, 2)
    }

    func testRegrantAndForegroundRequireNewLocation() {
        let provider = TestLocationProvider()
        let model = LocationManager(manager: provider)
        model.requestAccess()
        let location = CLLocation(coordinate: .init(latitude: 42, longitude: 23), altitude: 0,
                                  horizontalAccuracy: 10, verticalAccuracy: 0, timestamp: Date())
        model.receive(location)
        XCTAssertEqual(model.lastKnownLocation?.latitude, 42)
        provider.testStatus = .denied
        model.enterForeground()
        XCTAssertNil(model.lastKnownLocation)
        provider.testStatus = .authorizedWhenInUse
        model.enterForeground()
        model.requestAccess()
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
