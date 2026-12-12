import Foundation
import XCTest
@testable import NOCTOCore

final class EditorialCatalogueTests: XCTestCase {
    private func catalogue() throws -> [Venue] {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let content = try Data(contentsOf: root.appendingPathComponent("venues.json"))
        return try VenueRepositoryCore().decode(from: content)
    }

    func testEditorialCatalogueDecodesLocalDataWithoutNetwork() throws {
        let selection = try catalogue()
        XCTAssertGreaterThan(selection.count, 12)
        XCTAssertEqual(Set(selection.map(\.id)).count, selection.count)
        XCTAssertTrue(selection.allSatisfy { $0.editorial?.source != nil && $0.workingHours.isEmpty })
        let club = try XCTUnwrap(selection.first { $0.name == "Illuzion" })
        XCTAssertEqual(club.editorial?.schedule.status, .conflicting)
        XCTAssertTrue(club.editorial?.schedule.days.isEmpty == true)
        XCTAssertEqual(club.signalLabel, "Графикът се разминава")
    }

    func testPublishedFridayExtendsToSaturdayWithoutClaimingLiveState() throws {
        let club = try XCTUnwrap(try catalogue().first { $0.name == "Club Eleven" })
        let schedule = try XCTUnwrap(club.editorial?.schedule)
        XCTAssertEqual(schedule.timeZone, "Europe/Sofia")
        XCTAssertEqual(schedule.days.first { $0.day == .fri }?.display, "23:00–06:00 (+1 ден)")
        XCTAssertEqual(club.signalLabel, "Публикуван седмичен график")
    }

    func testNearbyDistinctIdentitiesDoNotBecomeOneVenueOrAnExactRoute() throws {
        let selection = try catalogue()
        let bedroom = try XCTUnwrap(selection.first { $0.name == "Bedroom Club" })
        let tellMe = try XCTUnwrap(selection.first { $0.name == "Tell Me" })
        XCTAssertNotEqual(bedroom.id, tellMe.id)
        XCTAssertFalse(bedroom.isMapVisible)
        XCTAssertFalse(tellMe.isMapVisible)
        XCTAssertEqual(bedroom.editorial?.photo, .fallback)
        XCTAssertTrue(bedroom.imageName.isEmpty)
    }

    func testLegacyFavoriteIDsMatchTheSameEditorialIdentity() throws {
        let selection = try catalogue()
        let known: [String: String] = [
            "A8E1F9E4-3C2A-4F3E-9B7D-123456789ABC": "Bedroom Club",
            "7C6B5A49-3817-46F5-A4B3-2C1D0E9F8A7B": "Carrusel Club",
            "19F2A3B4-C5D6-47E8-91A2-B3C4D5E6F708": "Бар Петък",
            "C1D2E3F4-A5B6-4789-90AB-CDEF12345678": "Tell Me",
            "0A1B2C3D-4E5F-4678-9ABC-DEF012345678": "Yalta Club",
            "1234ABCD-5678-4EF0-9ABC-DEF123456789": "Sense Rooftop Bar"
        ]
        for (uuid, name) in known {
            XCTAssertEqual(selection.first { $0.id.uuidString == uuid }?.name, name)
        }
        let retired = Set([
            "F5E4C3B2-A1D0-4F2E-8C7B-1A2B3C4D5E6F",
            "A1B2C3D4-E5F6-4789-A0B1-C2D3E4F5A607",
            "B0A9C8D7-E6F5-4321-9A8B-7C6D5E4F3A21",
            "D9E8F7A6-B5C4-4321-ABCD-EF0123456789",
            "E7F6A5B4-C3D2-4E1F-9A8B-0C1D2E3F4A5B",
            "F1E2D3C4-B5A6-4789-90AB-C1D2E3F4A5B6"
        ])
        XCTAssertTrue(Set(selection.map { $0.id.uuidString }).isDisjoint(with: retired))
    }
}
