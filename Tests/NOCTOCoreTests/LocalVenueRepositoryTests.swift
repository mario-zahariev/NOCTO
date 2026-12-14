import Foundation
import XCTest
@testable import NOCTOCore

final class LocalVenueRepositoryTests: XCTestCase {
    private func bundle(_ payload: Data?) throws -> Bundle {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".bundle")
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        addTeardownBlock { try FileManager.default.removeItem(at: url) }
        let info = ["CFBundleIdentifier": "com.nocto.test." + UUID().uuidString, "CFBundlePackageType": "BNDL"]
        try PropertyListEncoder().encode(info).write(to: url.appendingPathComponent("Info.plist"))
        try payload?.write(to: url.appendingPathComponent("venues.json"))
        return try XCTUnwrap(Bundle(url: url))
    }

    func testRealResourceAndReleaseContract() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let input = try Data(contentsOf: root.appendingPathComponent("venues.json"))
        let fixture = try bundle(input)
        let actual = try LocalVenueRepository(bundle: fixture, editorialCount: 50).loadVenues()
        XCTAssertEqual(actual, try JSONDecoder().decode([Venue].self, from: input))
        XCTAssertThrowsError(try LocalVenueRepository(bundle: fixture, editorialCount: 49).loadVenues())
        var rows = try XCTUnwrap(JSONSerialization.jsonObject(with: input) as? [[String: Any]])
        rows[0]["name"] = ""
        let damaged = try JSONSerialization.data(withJSONObject: rows)
        XCTAssertThrowsError(try VenueRepositoryCore().decode(from: damaged))
        rows[0]["name"] = "Example"
        rows[0].removeValue(forKey: "editorial")
        let mixed = try JSONSerialization.data(withJSONObject: rows)
        XCTAssertThrowsError(try VenueRepositoryCore().decode(from: mixed))
    }

    func testResourceFailures() throws {
        let venue = Venue(id: UUID(), name: "Test", type: .bar, latitude: 42, longitude: 23)
        let duplicate = try JSONEncoder().encode([venue, venue])
        let inputs: [(Data?, LocalVenueRepositoryError)] = [
            (nil, .missingResource), (Data(), .invalidData), (Data("{".utf8), .decodingFailure),
            (Data("[]".utf8), .noValidVenues), (duplicate, .decodingFailure)
        ]
        for (input, failure) in inputs {
            let sut = LocalVenueRepository(bundle: try bundle(input))
            XCTAssertThrowsError(try sut.loadVenues()) { error in
                XCTAssertEqual(error as? LocalVenueRepositoryError, failure)
            }
        }
    }
}
