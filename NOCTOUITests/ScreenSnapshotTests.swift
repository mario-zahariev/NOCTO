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

