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
        let add = app.buttons["detail-favorite"]
        XCTAssertTrue(add.waitForExistence(timeout: 10))
        XCTAssertEqual(add.label, "Добави в любими")
        add.tap()
        XCTAssertEqual(add.label, "Премахни от любими")
        app.terminate()
        app.launch()
        XCTAssertTrue(favoritesTab.waitForExistence(timeout: 20))
        favoritesTab.tap()
        let saved = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'favorite-row-'")).firstMatch
        XCTAssertTrue(saved.waitForExistence(timeout: 10))
        saved.tap()
        let remove = app.buttons["detail-favorite"]
        XCTAssertTrue(remove.waitForExistence(timeout: 10))
        XCTAssertEqual(remove.label, "Премахни от любими")
        remove.tap()
        app.terminate()
        app.launch()
        XCTAssertTrue(favoritesTab.waitForExistence(timeout: 20))
        favoritesTab.tap()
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
