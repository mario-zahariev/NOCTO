import XCTest

final class CatalogueEvidenceTests: XCTestCase {
    private let illuzionID = "40FB42F5-05C4-5111-BC87-3900EB5D9665"
    private let fallback = "Няма потвърдена снимка на заведението"

    @MainActor
    func testRealCatalogueScreens() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch()
        XCTAssertTrue(app.buttons["night-tab-home"].waitForExistence(timeout: 25))
        XCTAssertTrue(app.buttons["night-tab-pulse"].exists)
        let homeCard = app.buttons.matching(identifier: "venue-row-" + illuzionID).firstMatch
        reveal(homeCard, in: app)
        XCTAssertEqual(homeCard.label, "Illuzion")
        let unknown = app.buttons["venue-row-637B2483-EBF7-51F2-83AA-B05FD7B77090"]
        reveal(unknown, in: app)
        XCTAssertTrue((unknown.value as? String)?.contains("Работното време не е потвърдено") == true)
        capture("NOCTO-01-Home")

        if !homeCard.isHittable { app.swipeDown() }
        homeCard.tap()
        let favorite = app.buttons["detail-favorite"]
        XCTAssertTrue(favorite.waitForExistence(timeout: 10))
        XCTAssertEqual(favorite.label, "Добави в любими")
        XCTAssertGreaterThanOrEqual(favorite.frame.width, 44)
        XCTAssertGreaterThanOrEqual(favorite.frame.height, 44)
        XCTAssertTrue(app.staticTexts["Графикът се разминава"].firstMatch.exists)
        capture("NOCTO-02-Detail")
        favorite.tap()
        XCTAssertTrue(favorite.wait(for: \.label, toEqual: "Премахни от любими", timeout: 8))
        checkAddressLookup(in: app)
        reveal(app.staticTexts[fallback].firstMatch, in: app)

        app.buttons["night-tab-map"].tap()
        XCTAssertTrue(app.maps.firstMatch.waitForExistence(timeout: 25))
        let ready = expectation(description: "MapKit renderer settles")
        DispatchQueue.main.asyncAfter(deadline: .now() + 5) { ready.fulfill() }
        wait(for: [ready], timeout: 7)
        capture("NOCTO-03-Map")
        checkPersistedFavorite(in: app)
        app.buttons["night-tab-profile"].tap()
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
        let subtitle = app.staticTexts["Светлинна ос на нощта"].firstMatch
        XCTAssertTrue(subtitle.exists)
        XCTAssertGreaterThan(subtitle.frame.height, 45, "Accessibility subtitle should use multiple lines")
        capture("NOCTO-05-Large-Type-Home")
        reveal(link, in: app)
        link.tap()
        XCTAssertTrue(app.buttons["detail-favorite"].exists)
        capture("NOCTO-06-Large-Type-Detail")
        reveal(app.staticTexts[fallback].firstMatch, in: app)
    }

    @MainActor
    private func verifyOperatorReference(in app: XCUIApplication) {
        app.terminate()
        app.launch()
        let first = app.buttons["venue-row-" + illuzionID]
        reveal(first, in: app)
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
        let tab = app.buttons["night-tab-favorites"]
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
    private func reveal(_ element: XCUIElement, in app: XCUIApplication) {
        for _ in 0..<12 where !element.isHittable { app.swipeUp() }
        XCTAssertTrue(element.exists)
    }

    @MainActor
    func testMapReturnKeepsVenueAndEditedTime() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch()
        XCTAssertTrue(app.buttons["Планиране"].waitForExistence(timeout: 25))
        app.buttons["Планиране"].tap()
        let mapTab = app.buttons["night-tab-map"]
        mapTab.tap()
        let preview = app.buttons["map-preview-name"]
        XCTAssertTrue(preview.waitForExistence(timeout: 15))
        let name = preview.label
        if app.buttons["Свий"].exists { app.buttons["Свий"].tap() }
        for useTab in [false, true] {
            preview.tap()
            XCTAssertTrue(app.buttons["detail-favorite"].waitForExistence(timeout: 10))
            let slider = app.descendants(matching: .any)["night-axis"].firstMatch
            XCTAssertTrue(slider.waitForExistence(timeout: 5))
            let step = useTab ? 29.0 : 28.0
            let fraction = (7 + (slider.frame.width - 14) * CGFloat(step) / 44) / slider.frame.width
            slider.coordinate(withNormalizedOffset: CGVector(dx: fraction, dy: 0.5)).tap()
            let expected = useTab ? "02:15" : "02:00"
            XCTAssertEqual(app.staticTexts["night-time"].firstMatch.label, expected)
            if useTab { mapTab.tap() } else { app.navigationBars.buttons.firstMatch.tap() }
            XCTAssertTrue(preview.waitForExistence(timeout: 10))
            XCTAssertEqual(preview.label, name)
            XCTAssertEqual(app.staticTexts["map-time"].label, expected)
        }
        capture("NOCTO-12-Map-Return")
    }

    @MainActor
    func testNightState() {
        let app = XCUIApplication()
        app.launch()
        XCTAssertTrue(app.buttons["night-tab-home"].waitForExistence(timeout: 25))
        app.buttons["Планиране"].tap()
        let clock = app.staticTexts["night-time"].firstMatch
        XCTAssertEqual(clock.label, "22:45")
        app.buttons["night-tab-pulse"].tap()
        XCTAssertTrue(app.staticTexts["По публикуван график"].waitForExistence(timeout: 8))
        XCTAssertEqual(clock.label, "22:45")
        capture("NOCTO-10-Pulse")
        app.buttons["night-tab-profile"].tap()
        XCTAssertTrue(app.buttons["Редактирай"].waitForExistence(timeout: 8))
        capture("NOCTO-11-Pass")
        app.buttons["Редактирай"].tap()
        XCTAssertTrue(app.buttons["Избери снимка"].waitForExistence(timeout: 8))
        app.buttons["Отказ"].tap()
    }


    @MainActor
    func testHorizonColor() {
        compareHorizon(mode: "Color", flags: [], accessibility: false)
    }

    @MainActor
    func testHorizonMonochrome() {
        compareHorizon(mode: "Mono", flags: ["--horizon-mono"], accessibility: false)
    }

    @MainActor
    func testHorizonReducedMaximumType() {
        compareHorizon(
            mode: "AX5-ReduceMotion",
            flags: [
                "--horizon-reduce-motion", "-UIPreferredContentSizeCategoryName",
                "UICTContentSizeCategoryAccessibilityXXXL"
            ],
            accessibility: true
        )
    }

    @MainActor
    func testHorizonMonochromeReducedMaximumType() {
        compareHorizon(
            mode: "AX5-Mono-ReduceMotion",
            flags: ["--horizon-mono", "--horizon-reduce-motion",
                    "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"],
            accessibility: true
        )
    }

    @MainActor
    private func compareHorizon(mode: String, flags: [String], accessibility: Bool) {
        continueAfterFailure = false
        for prototype in [false, true] {
            let app = XCUIApplication()
            app.launchArguments += ["--horizon-journey"] + flags + (prototype ? ["--one-horizon"] : [])
            app.launch()
            let prefix = mode + (prototype ? "-Prototype" : "-Control")
            let home = v4Tab("home", "Начало", in: app, accessibility: accessibility)
            XCTAssertTrue(home.waitForExistence(timeout: 25))
            let plan = app.buttons["Планиране"]
            reveal(plan, in: app)
            XCTAssertTrue(plan.isHittable)
            plan.tap()
            let homeTime = app.staticTexts["night-time"].firstMatch
            XCTAssertTrue(homeTime.wait(for: \.label, toEqual: "22:45", timeout: 10))
            if accessibility { XCTAssertGreaterThan(homeTime.frame.height, 22) }
            capture(prefix + "-01-Home")

            let featured = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "featured-row-")).firstMatch
            reveal(featured, in: app)
            let expectedVenue = featured.label
            let mapLink = app.buttons["home-show-map"]
            reveal(mapLink, in: app)
            XCTAssertTrue(mapLink.isHittable)
            mapLink.tap()
            let map = app.maps.firstMatch
            XCTAssertTrue(map.waitForExistence(timeout: 25))
            let mapTime = app.staticTexts["map-time"]
            let preview = app.buttons["map-preview-name"]
            XCTAssertTrue(preview.wait(for: \.label, toEqual: expectedVenue, timeout: 12))
            XCTAssertEqual(mapTime.label, "22:45")
            settleHorizonMap()
            let beforePan = camera(in: mapTime)
            if !accessibility {
                let left = map.coordinate(withNormalizedOffset: CGVector(dx: 0.25, dy: 0.55))
                let right = map.coordinate(withNormalizedOffset: CGVector(dx: 0.68, dy: 0.55))
                left.press(forDuration: 0.10, thenDragTo: right)
                settleHorizonMap()
            }
            let before = camera(in: mapTime)
            if !accessibility {
                XCTAssertGreaterThan(abs(before[1] - beforePan[1]), 0.00025, "Map camera must have moved")
            }
            let detailAction = app.buttons["map-preview-details"]
            XCTAssertTrue(detailAction.isHittable)
            XCTAssertLessThanOrEqual(
                detailAction.frame.maxY, v4Tab("map", "Карта", in: app, accessibility: accessibility).frame.minY
            )
            capture(prefix + "-02-Map")
            detailAction.tap()
            XCTAssertTrue(app.buttons["detail-favorite"].waitForExistence(timeout: 10))
            XCTAssertTrue(app.staticTexts[expectedVenue].exists)
            XCTAssertTrue(app.staticTexts["night-time"].firstMatch.wait(for: \.label, toEqual: "22:45", timeout: 10))
            capture(prefix + "-03-Detail")

            let back = app.navigationBars.buttons.firstMatch
            XCTAssertTrue(back.isHittable)
            back.tap()
            XCTAssertTrue(preview.wait(for: \.label, toEqual: expectedVenue, timeout: 10))
            XCTAssertEqual(mapTime.label, "22:45")
            settleHorizonMap()
            let after = camera(in: mapTime)
            for i in 0..<4 {
                XCTAssertEqual(after[i], before[i], accuracy: i < 2 ? 0.00015 : 0.0004)
            }
            capture(prefix + "-04-Back")
            app.terminate()
        }
    }

    @MainActor
    private func camera(in element: XCUIElement) -> [Double] {
        let state = (element.value as? String ?? "").split(separator: "|").compactMap { Double($0) }
        XCTAssertEqual(state.count, 4)
        return state.count == 4 ? state : Array(repeating: .nan, count: 4)
    }

    @MainActor
    private func settleHorizonMap() {
        let settled = expectation(description: "MapKit camera and imagery settle")
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) { settled.fulfill() }
        wait(for: [settled], timeout: 5)
    }

    @MainActor
    func testV4VisualTour() {
        let app = XCUIApplication()
        app.launch()
        captureV4Tour(in: app, accessibility: false)
    }

    @MainActor
    func testV4VisualTourAtMaximumTextSize() {
        let app = XCUIApplication()
        app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        app.launch()
        captureV4Tour(in: app, accessibility: true)
    }

    @MainActor
    private func captureV4Tour(in app: XCUIApplication, accessibility: Bool) {
        continueAfterFailure = false
        let home = v4Tab("home", "Начало", in: app, accessibility: accessibility)
        XCTAssertTrue(home.waitForExistence(timeout: 25))
        let plan = app.buttons["Планиране"]
        reveal(plan, in: app)
        XCTAssertTrue(plan.isHittable)
        plan.tap()
        XCTAssertTrue(app.staticTexts["night-time"].firstMatch.wait(for: \.label, toEqual: "22:45", timeout: 10))
        capture("V4-01-Home")

        let row = app.buttons.matching(identifier: "venue-row-" + illuzionID).firstMatch
        reveal(row, in: app)
        XCTAssertTrue(row.isHittable)
        row.tap()
        let favorite = app.buttons["detail-favorite"]
        XCTAssertTrue(favorite.waitForExistence(timeout: 10))
        capture("V4-06-Detail")
        reveal(favorite, in: app)
        XCTAssertTrue(favorite.isHittable)
        if favorite.label == "Добави в любими" { favorite.tap() }
        XCTAssertTrue(favorite.wait(for: \.label, toEqual: "Премахни от любими", timeout: 10))

        v4Tab("map", "Карта", in: app, accessibility: accessibility).tap()
        XCTAssertTrue(app.maps.firstMatch.waitForExistence(timeout: 25))
        let mapReady = expectation(description: "Allow MapKit to render after its accessibility element appears")
        DispatchQueue.main.asyncAfter(deadline: .now() + 5) { mapReady.fulfill() }
        wait(for: [mapReady], timeout: 8)
        let details = app.buttons["map-preview-details"]
        let mapTab = v4Tab("map", "Карта", in: app, accessibility: accessibility)
        XCTAssertTrue(details.waitForExistence(timeout: 10))
        XCTAssertTrue(details.isHittable, "The map card must expose its Details action")
        XCTAssertLessThanOrEqual(details.frame.maxY, mapTab.frame.minY)
        let preview = app.buttons["map-preview-name"]
        let selectedName = preview.label
        let mapTime = app.staticTexts["map-time"].label
        capture("V4-02-Map")
        details.tap()
        XCTAssertTrue(app.buttons["detail-favorite"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts[selectedName].exists)
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(preview.waitForExistence(timeout: 10))
        XCTAssertEqual(preview.label, selectedName)
        XCTAssertEqual(app.staticTexts["map-time"].label, mapTime)

        v4Tab("favorites", "Любими", in: app, accessibility: accessibility).tap()
        let saved = app.buttons["favorite-row-" + illuzionID]
        XCTAssertTrue(saved.waitForExistence(timeout: 12))
        capture("V4-03-Favorites")
        let remove = app.buttons["favorite-toggle-" + illuzionID]
        reveal(remove, in: app)
        XCTAssertTrue(remove.isHittable)
        remove.tap()
        XCTAssertTrue(app.staticTexts["Няма запазени места"].waitForExistence(timeout: 10))
        capture("V4-07-Favorites-Empty")

        v4Tab("pulse", "Пулс", in: app, accessibility: accessibility).tap()
        XCTAssertTrue(app.staticTexts["По публикуван график"].waitForExistence(timeout: 10))
        capture("V4-04-Pulse")

        v4Tab("profile", "Профил", in: app, accessibility: accessibility).tap()
        XCTAssertTrue(app.buttons["Редактирай"].waitForExistence(timeout: 10))
        capture("V4-05-Profile")
    }

    @MainActor
    private func v4Tab(
        _ id: String, _ label: String, in app: XCUIApplication, accessibility: Bool
    ) -> XCUIElement {
        accessibility ? app.tabBars.buttons[label] : app.buttons["night-tab-" + id]
    }

    @MainActor
    private func capture(_ name: String) {
        let photo = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        photo.name = name
        photo.lifetime = .keepAlways
        add(photo)
    }
}
