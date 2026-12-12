import XCTest

final class CatalogueEvidenceTests: XCTestCase {
    @MainActor
    func testRealCatalogueScreens() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch()
        let tabs = app.tabBars
        let home = tabs.buttons["Начало"]
        XCTAssertTrue(home.waitForExistence(timeout: 25))
        XCTAssertFalse(tabs.buttons["Пулс"].exists)

        let link = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'venue-details-'")).firstMatch
        XCTAssertTrue(link.waitForExistence(timeout: 15))
        let venue = link.label
        let venueID = link.identifier
        XCTAssertTrue(venueID.hasPrefix("venue-details-"))
        XCTAssertFalse(venue.isEmpty)
        capture("NOCTO-01-Home")

        link.tap()
        let favorite = app.buttons["Добави в любими"].firstMatch
        XCTAssertTrue(favorite.waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["Графика на NOCTO · без потвърдена снимка"].waitForExistence(timeout: 10))
        capture("NOCTO-02-Detail")
        favorite.tap()
        XCTAssertTrue(app.buttons["Премахни от любими"].firstMatch.waitForExistence(timeout: 8))

        tabs.buttons["Карта"].tap()
        XCTAssertTrue(app.maps.firstMatch.waitForExistence(timeout: 25))
        let ready = expectation(description: "MapKit renderer settles")
        DispatchQueue.main.asyncAfter(deadline: .now() + 5) { ready.fulfill() }
        wait(for: [ready], timeout: 7)
        capture("NOCTO-03-Map")

        app.terminate()
        app.launch()
        let favoritesTab = tabs.buttons["Любими"]
        XCTAssertTrue(favoritesTab.waitForExistence(timeout: 25))
        favoritesTab.tap()
        let savedVenue = app.buttons.matching(identifier: venueID).firstMatch
        XCTAssertTrue(savedVenue.waitForExistence(timeout: 12))
        XCTAssertEqual(savedVenue.label, venue)
        capture("NOCTO-04-Favorites")
        print("NOCTO_CATALOGUE_EVIDENCE: start, \(venue), map, saved venue after relaunch")
    }

    @MainActor
    private func capture(_ name: String) {
        let photo = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        photo.name = name
        photo.lifetime = .keepAlways
        add(photo)
    }
}
