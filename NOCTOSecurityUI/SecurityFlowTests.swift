import XCTest

final class SecurityFlowTests: XCTestCase {
    @MainActor
    func testFavoritesAndForeground() {
        let app = XCUIApplication()
        app.launch()
        let favoritesTab = app.tabBars.buttons["Любими"]
        XCTAssertTrue(favoritesTab.waitForExistence(timeout: 20))
        let venue = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'venue-row-'")).firstMatch
        XCTAssertTrue(venue.waitForExistence(timeout: 10))
        venue.tap()
        let add = app.buttons["Добави в любими"]
        XCTAssertTrue(add.waitForExistence(timeout: 10))
        add.tap()
        XCTAssertTrue(app.buttons["Премахни от любими"].exists)
        app.terminate()
        app.launch()
        favoritesTab.tap()
        let remove = app.buttons["Премахни от любими"].firstMatch
        XCTAssertTrue(remove.waitForExistence(timeout: 10))
        // Scroll cards may group child controls into the enclosing navigation link.
        remove.tap()
        XCTAssertTrue(app.staticTexts["Няма запазени места"].waitForExistence(timeout: 10))
        app.tabBars.buttons["Карта"].tap()
        XCTAssertTrue(app.maps.firstMatch.waitForExistence(timeout: 15))
        XCUIDevice.shared.press(.home)
        app.activate()
        XCTAssertTrue(app.maps.firstMatch.waitForExistence(timeout: 10))
    }

    @MainActor
    func testDiscoveryAndMapWithConfiguredPermission() {
        let app = XCUIApplication()
        app.launch()
        let row = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'venue-row-'")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 20))
        app.tabBars.buttons["Карта"].tap()
        XCTAssertTrue(app.maps.firstMatch.waitForExistence(timeout: 15))
    }
}
