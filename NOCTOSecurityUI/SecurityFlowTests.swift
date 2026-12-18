import CoreLocation
import XCTest

final class SecurityFlowTests: XCTestCase {
    @MainActor
    func testFavoritesAndForeground() {
        let app = XCUIApplication()
        app.launch()
        let favoritesTab = app.buttons["night-tab-favorites"]
        XCTAssertTrue(favoritesTab.waitForExistence(timeout: 20))
        let venue = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'venue-row-'")).firstMatch
        XCTAssertTrue(venue.waitForExistence(timeout: 10))
        let savedID = String(venue.identifier.dropFirst("venue-row-".count))
        venue.tap()
        let add = app.buttons["detail-favorite"]
        XCTAssertTrue(add.waitForExistence(timeout: 10))
        XCTAssertEqual(add.label, "Добави в любими")
        add.tap()
        XCTAssertTrue(add.wait(for: \.label, toEqual: "Премахни от любими", timeout: 5))
        app.terminate()
        app.launch()
        XCTAssertTrue(favoritesTab.waitForExistence(timeout: 20))
        favoritesTab.tap()
        let saved = app.buttons["favorite-row-" + savedID]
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
        app.buttons["night-tab-map"].tap()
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
        let nearby = app.buttons["nearby-order"]
        let editorialID = row.identifier
        XCTAssertTrue(nearby.waitForExistence(timeout: 5))
        XCTAssertEqual(nearby.label, "Наблизо")
        nearby.tap()
        if let firstID = ProcessInfo.processInfo.environment["NOCTO_EXPECTED_FIRST_ID"] {
            XCTAssertTrue(app.staticTexts["Локацията е изключена. Можеш да я разрешиш от Настройки."].waitForExistence(timeout: 10))
            XCTAssertEqual(row.identifier, "venue-row-" + firstID)
        } else {
            // Supply a new fix after opt-in, including after regrant. A pre-launch fix may have expired.
            XCUIDevice.shared.location = XCUILocation(location: CLLocation(latitude: 42.6978, longitude: 23.3220))
            defer { XCUIDevice.shared.location = nil }
            XCTAssertTrue(app.staticTexts["По разстояние до ориентирите"].waitForExistence(timeout: 20))
            XCTAssertNotEqual(row.identifier, editorialID)
            nearby.tap()
            XCTAssertTrue(nearby.wait(for: \.label, toEqual: "Наблизо", timeout: 5))
            XCTAssertEqual(row.identifier, editorialID)
        }
        app.buttons["night-tab-map"].tap()
        XCTAssertTrue(app.maps.firstMatch.waitForExistence(timeout: 15))
    }
}
