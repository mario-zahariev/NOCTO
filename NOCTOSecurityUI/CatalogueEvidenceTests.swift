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

    @MainActor
    func testRepeatDetailAndEdgeBack() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch()
        XCTAssertTrue(app.buttons["Планиране"].waitForExistence(timeout: 25))
        app.buttons["Планиране"].tap()
        let row = app.buttons["venue-row-" + illuzionID]
        reveal(row, in: app)
        let y = row.frame.midY
        for pass in 1...4 {
            XCTAssertTrue(row.isHittable)
            row.tap()
            XCTAssertTrue(app.buttons["detail-favorite"].waitForExistence(timeout: 10))
            XCTAssertTrue(app.staticTexts["Illuzion"].firstMatch.exists)
            if pass.isMultiple(of: 2) {
                let left = app.coordinate(withNormalizedOffset: CGVector(dx: 0.004, dy: 0.46))
                left.press(forDuration: 0.08, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.88, dy: 0.46)))
            } else {
                app.navigationBars.buttons.firstMatch.tap()
            }
            XCTAssertTrue(row.waitForExistence(timeout: 10))
            XCTAssertTrue(row.isHittable)
            print("NOCTO_RETURN pass=\(pass) offsetDelta=\(row.frame.midY - y)")
        }
    }

    @MainActor
    func testListFiltersAndUndo() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch()
        func tap(_ id: String) {
            let item = app.buttons[id].firstMatch
            reveal(item, in: app)
            XCTAssertTrue(item.isHittable)
            item.tap()
        }
        XCTAssertTrue(app.buttons["Планиране"].waitForExistence(timeout: 25))
        tap("Планиране")
        tap("venue-row-" + illuzionID)
        let heart = app.buttons["detail-favorite"]
        XCTAssertTrue(heart.waitForExistence(timeout: 10))
        if heart.label == "Добави в любими" { heart.tap() }
        tap("night-tab-favorites")
        let row = app.buttons["favorite-row-" + illuzionID]
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        tap("favorite-toggle-" + illuzionID)
        XCTAssertTrue(app.buttons["Отмени"].waitForExistence(timeout: 4))
        app.buttons["Отмени"].tap()
        XCTAssertTrue(row.waitForExistence(timeout: 8))
        row.tap()
        XCTAssertTrue(heart.waitForExistence(timeout: 10))
        XCTAssertEqual(heart.label, "Премахни от любими")
        heart.tap()
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(app.staticTexts["Няма запазени места"].waitForExistence(timeout: 8))
        tap("Открий места за вечерта")
        XCTAssertTrue(app.buttons["night-tab-home"].isSelected)
        tap("night-tab-map")
        XCTAssertTrue(app.maps.firstMatch.waitForExistence(timeout: 20))
        tap("Списък с места")
        XCTAssertTrue(app.buttons["Готово"].waitForExistence(timeout: 8))
        capture("V4-08-MapList")
        tap("Готово")
        tap("night-tab-pulse")
        for title in ["След 02:00", "До сутринта", "Коктейл и разговор"] {
            tap(title)
            XCTAssertTrue(app.buttons[title].firstMatch.isSelected)
        }
        capture("V4-09-PulseFilter")
        let result = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'venue-row-'")).firstMatch
        reveal(result, in: app)
        let selected = result.label
        result.tap()
        XCTAssertTrue(heart.waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts[selected].firstMatch.exists)
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(app.buttons["Коктейл и разговор"].firstMatch.isSelected)
    }

    @MainActor
    func testProfileSheetsAndPrivacy() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch()
        let profile = app.buttons["night-tab-profile"]
        XCTAssertTrue(profile.waitForExistence(timeout: 25))
        profile.tap()
        let edit = app.buttons["Редактирай"]
        XCTAssertTrue(edit.waitForExistence(timeout: 8))
        edit.tap()
        let field = app.textFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        capture("V4-10-Editor")
        field.tap()
        field.typeText("Test")
        app.buttons["Запази"].tap()
        XCTAssertTrue(app.staticTexts["Test"].waitForExistence(timeout: 10))
        app.terminate()
        app.launch()
        XCTAssertTrue(profile.waitForExistence(timeout: 25))
        profile.tap()
        XCTAssertTrue(app.staticTexts["Test"].waitForExistence(timeout: 10))
        let privacy = app.buttons["Поверителност"]
        reveal(privacy, in: app)
        privacy.tap()
        XCTAssertTrue(app.staticTexts["Локация"].waitForExistence(timeout: 10))
        capture("V4-11-Privacy")
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(privacy.waitForExistence(timeout: 8))
    }

    @MainActor
    func testScrollPerformance() {
        let app = XCUIApplication()
        app.launch()
        XCTAssertTrue(app.buttons["night-tab-home"].waitForExistence(timeout: 25))
        let options = XCTMeasureOptions()
        options.iterationCount = 3
        measure(metrics: [XCTOSSignpostMetric.scrollingAndDecelerationMetric], options: options) {
            app.swipeUp(velocity: .fast)
            app.swipeDown(velocity: .fast)
        }
    }

    @MainActor
    func testEveryVenueRoundTrip() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch()
        XCTAssertTrue(app.buttons["Планиране"].waitForExistence(timeout: 25))
        app.buttons["Планиране"].tap()
        // Use a single accessibility snapshot per scroll rather than dozens of remote frame queries.
        let height = app.frame.height
        func visibleRows(_ item: XCUIElementSnapshot) -> [String] {
            if item.identifier.hasPrefix("venue-row-") || item.identifier.hasPrefix("featured-row-") {
                return item.frame.midY > 66 && item.frame.midY < height - 122 ? [item.identifier] : []
            }
            return item.children.flatMap { visibleRows($0) }
        }
        let heart = app.buttons["detail-favorite"]
        var visited = Set<String>()
        var stale = 0
        for _ in 0..<55 {
            let before = visited.count
            let candidates = visibleRows(try app.snapshot())
            for id in candidates where !visited.contains(id) {
                let row = app.buttons[id].firstMatch
                if !row.isHittable { continue }
                let name = row.label
                row.tap()
                XCTAssertTrue(heart.waitForExistence(timeout: 10))
                XCTAssertEqual(heart.value as? String, name)
                XCTAssertTrue(app.staticTexts[name].firstMatch.exists)
                app.navigationBars.buttons.firstMatch.tap()
                XCTAssertTrue(row.waitForExistence(timeout: 10))
                visited.insert(id)
                print("NOCTO_ROUNDTRIP \(visited.count) \(id) \(name)")
            }
            if visited.count == 50 { break }
            stale = before == visited.count ? stale + 1 : 0
            if stale >= 3 { break }
            let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.52, dy: 0.73))
            let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.52, dy: 0.29))
            start.press(forDuration: 0.12, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: 0.25)
        }
        XCTAssertEqual(visited.count, 50)
    }

    @MainActor
    func testAxisDirectionAndDragBetweenTabs() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch()
        XCTAssertTrue(app.buttons["Планиране"].waitForExistence(timeout: 25))
        app.buttons["Планиране"].tap()
        let axis = app.descendants(matching: .any)["night-axis"].firstMatch
        XCTAssertTrue(axis.waitForExistence(timeout: 8))
        let y = axis.frame.midY
        let start = axis.coordinate(withNormalizedOffset: CGVector(dx: 0.75, dy: 0.50))
        let end = start.withOffset(CGVector(dx: 0, dy: -140))
        start.press(forDuration: 0.08, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: 0.15)
        let clock = app.staticTexts["night-time"].firstMatch
        print("NOCTO_VERTICAL axisBefore=\(y) after=\(axis.frame.midY) time=\(clock.label)")
        capture("V4-12-VerticalGesture")
        let home = app.buttons["night-tab-home"]
        let pulse = app.buttons["night-tab-pulse"]
        home.press(forDuration: 0.12, thenDragTo: pulse)
        XCTAssertTrue(app.staticTexts["По публикуван график"].waitForExistence(timeout: 10))
        if clock.exists { XCTAssertEqual(clock.label, "22:45", "A vertical scroll should not select a different time") }
    }

    @MainActor
    func testDeniedLocationAndMapHandoff() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch()
        let nearby = app.buttons["nearby-order"]
        XCTAssertTrue(nearby.waitForExistence(timeout: 25))
        nearby.tap()
        let notice = app.staticTexts["Локацията е изключена. Можеш да я разрешиш от Настройки."]
        XCTAssertTrue(notice.waitForExistence(timeout: 12))
        let first = app.buttons["venue-row-" + illuzionID]
        reveal(first, in: app)
        first.tap()
        XCTAssertTrue(app.buttons["detail-favorite"].waitForExistence(timeout: 10))
        let show = app.buttons["Виж на картата"]
        reveal(show, in: app)
        show.tap()
        let title = app.buttons["map-preview-name"]
        XCTAssertTrue(title.wait(for: \.label, toEqual: "Illuzion", timeout: 15))
        capture("V4-13-MapDenied")
        if app.buttons["Свий"].exists {
            app.buttons["Свий"].tap()
            XCTAssertTrue(app.buttons["Покажи"].waitForExistence(timeout: 8))
            app.buttons["Покажи"].tap()
        }
        app.buttons["night-tab-home"].tap()
        XCTAssertTrue(app.buttons["detail-favorite"].waitForExistence(timeout: 10))
        app.buttons["night-tab-home"].tap()
        XCTAssertTrue(first.waitForExistence(timeout: 10))
    }

    @MainActor
    func testFeaturedVenueChangesTimeAndReturns() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch()
        XCTAssertTrue(app.buttons["Планиране"].waitForExistence(timeout: 25))
        app.buttons["Планиране"].tap()
        let featured = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'featured-row-'")).firstMatch
        XCTAssertTrue(featured.waitForExistence(timeout: 10))
        let old = featured.label
        featured.tap()
        XCTAssertTrue(app.buttons["detail-favorite"].waitForExistence(timeout: 10))
        let axis = app.descendants(matching: .any)["night-axis"].firstMatch
        XCTAssertTrue(axis.waitForExistence(timeout: 8))
        let fraction = (7 + (axis.frame.width - 14) * 29 / 44) / axis.frame.width
        axis.coordinate(withNormalizedOffset: CGVector(dx: fraction, dy: 0.5)).tap()
        XCTAssertEqual(app.staticTexts["night-time"].firstMatch.label, "02:15")
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(featured.waitForExistence(timeout: 8))
        print("NOCTO_FEATURE before=\(old) after=\(featured.label)")
        XCTAssertEqual(app.staticTexts["night-time"].firstMatch.label, "02:15")
        capture("V4-14-FeaturedReturn")
    }
}
