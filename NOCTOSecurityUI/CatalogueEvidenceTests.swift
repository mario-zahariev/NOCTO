import XCTest

final class CatalogueEvidenceTests: XCTestCase {
    private let illuzionID = "40FB42F5-05C4-5111-BC87-3900EB5D9665"
    private let fallback = "Графика на NOCTO · без потвърдена снимка"

    @MainActor
    func testRealCatalogueScreens() {
        continueAfterFailure = false
        let app = XCUIApplication()
        let tabs = app.tabBars
        app.launch()
        XCTAssertTrue(tabs.buttons["Начало"].waitForExistence(timeout: 25))
        XCTAssertFalse(tabs.buttons["Пулс"].exists)
        let homeCard = app.buttons.matching(identifier: "venue-row-" + illuzionID).firstMatch
        XCTAssertTrue(homeCard.waitForExistence(timeout: 15))
        XCTAssertEqual(homeCard.label, "Illuzion")
        let unknown = app.buttons["venue-row-637B2483-EBF7-51F2-83AA-B05FD7B77090"]
        XCTAssertTrue(unknown.waitForExistence(timeout: 10))
        XCTAssertTrue((unknown.value as? String)?.contains("Работното време не е потвърдено") == true)
        capture("NOCTO-01-Home")

        homeCard.tap()
        let favorite = app.buttons["detail-favorite"]
        XCTAssertTrue(favorite.waitForExistence(timeout: 10))
        XCTAssertEqual(favorite.label, "Добави в любими")
        XCTAssertGreaterThanOrEqual(favorite.frame.width, 44)
        XCTAssertGreaterThanOrEqual(favorite.frame.height, 44)
        XCTAssertTrue(app.staticTexts[fallback].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["Графикът се разминава"].exists)
        capture("NOCTO-02-Detail")
        favorite.tap()
        XCTAssertTrue(favorite.wait(for: \.label, toEqual: "Премахни от любими", timeout: 8))
        checkAddressLookup(in: app)

        tabs.buttons["Карта"].tap()
        XCTAssertTrue(app.maps.firstMatch.waitForExistence(timeout: 25))
        let ready = expectation(description: "MapKit renderer settles")
        DispatchQueue.main.asyncAfter(deadline: .now() + 5) { ready.fulfill() }
        wait(for: [ready], timeout: 7)
        capture("NOCTO-03-Map")
        checkPersistedFavorite(in: app)
        tabs.buttons["Профил"].tap()
        let privacy = app.buttons["Поверителност"]
        XCTAssertTrue(privacy.waitForExistence(timeout: 10))
        if !privacy.isHittable { app.swipeUp() }
        privacy.tap()
        XCTAssertTrue(app.staticTexts["Локация"].waitForExistence(timeout: 10))
        capture("NOCTO-08-Privacy")
        verifyOperatorReference(in: app)
        print("NOCTO_AUDIT: catalogue, schedule, fallback, address search, map, saved ID after restart, removal")
    }

    @MainActor
    func testLargestRequestedContentSize() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        app.launch()
        XCTAssertTrue(app.tabBars.buttons["Начало"].waitForExistence(timeout: 25))
        let link = app.buttons.matching(identifier: "venue-row-" + illuzionID).firstMatch
        XCTAssertTrue(link.waitForExistence(timeout: 20))
        let subtitle = app.staticTexts["Интелигентен гид за нощна София"].firstMatch
        XCTAssertTrue(subtitle.exists)
        XCTAssertGreaterThan(subtitle.frame.height, 45, "Accessibility subtitle should use multiple lines")
        capture("NOCTO-05-Large-Type-Home")
        link.tap()
        XCTAssertTrue(app.staticTexts[fallback].waitForExistence(timeout: 12))
        XCTAssertTrue(app.buttons["detail-favorite"].exists)
        capture("NOCTO-06-Large-Type-Detail")
    }

    @MainActor
    private func verifyOperatorReference(in app: XCUIApplication) {
        app.terminate()
        app.launch()
        let first = app.buttons["venue-row-" + illuzionID]
        XCTAssertTrue(first.waitForExistence(timeout: 20))
        let conte = app.buttons["venue-row-00CA334D-77A9-5E18-BF35-C8BCBFD0CFAB"]
        for _ in 0..<4 where !conte.isHittable { app.swipeUp() }
        XCTAssertTrue(conte.isHittable)
        conte.tap()
        XCTAssertTrue(app.buttons["detail-favorite"].waitForExistence(timeout: 10))
        checkAddressLookup(in: app, name: "NOCTO-09-Operator-Reference")
    }

    @MainActor
    private func checkAddressLookup(in app: XCUIApplication, name: String = "NOCTO-07-Address-Lookup") {
        let address = app.descendants(matching: .any)["Потърси адреса в Карти"].firstMatch
        for _ in 0..<4 where !address.isHittable { app.swipeUp() }
        XCTAssertTrue(address.exists)
        XCTAssertTrue(app.staticTexts["Точният вход не е потвърден."].exists)
        XCTAssertFalse(app.buttons["Отвори маршрут"].exists)
        capture(name)
    }

    @MainActor
    private func checkPersistedFavorite(in app: XCUIApplication) {
        app.terminate()
        app.launch()
        let tab = app.tabBars.buttons["Любими"]
        XCTAssertTrue(tab.waitForExistence(timeout: 25))
        tab.tap()
        let row = app.buttons.matching(identifier: "favorite-row-" + illuzionID).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 12))
        XCTAssertEqual(row.label, "Illuzion")
        capture("NOCTO-04-Favorites")
        let remove = app.buttons["favorite-toggle-" + illuzionID]
        XCTAssertEqual(remove.label, "Премахни от любими")
        remove.tap()
        XCTAssertTrue(app.staticTexts["Няма запазени места"].waitForExistence(timeout: 8))
        XCTAssertFalse(row.exists)
    }

    @MainActor
    private func capture(_ name: String) {
        let photo = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        photo.name = name
        photo.lifetime = .keepAlways
        add(photo)
    }
}
