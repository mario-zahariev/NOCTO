import Foundation
import XCTest
import os
@testable import NOCTOAppLogic
import NOCTOCore

final class VenueDataSourceTests: XCTestCase {
    private var remoteURL: URL {
        URL(string: "https://example.com/venues.json") ?? URL(fileURLWithPath: "/venues.json")
    }

    func testLocalSourceStillLoadsFromInjectedRepository() async throws {
        let expected = [makeVenue(name: "Local Club")]
        let sut = LocalVenueDataSource(repository: StubLocalRepository(result: .success(expected)))

        let venues = try await sut.loadVenues()

        XCTAssertEqual(venues, expected)
    }

    func testLocalSourceMapsRepositoryError() async {
        let sut = LocalVenueDataSource(repository: StubLocalRepository(result: .failure(.missingResource)))

        await assertVenueDataSourceError(.local(.missingResource)) {
            _ = try await sut.loadVenues()
        }
    }

    @MainActor
    func testLocalSourceLoadsInjectedRepositoryOffMainThread() async throws {
        let repository = ThreadCapturingLocalRepository(result: .success([makeVenue(name: "Background Club")]))
        let sut = LocalVenueDataSource(repository: repository)

        _ = try await sut.loadVenues()

        XCTAssertEqual(repository.didLoadOnMainThread, false)
    }

    func testRepositoryDelegatesToAsyncSource() async throws {
        let source = StubVenueDataSource(result: .success([makeVenue(name: "Delegated Club")]))
        let sut = VenueRepository(dataSource: source)

        let venues = try await sut.loadVenues()

        XCTAssertEqual(source.loadCount, 1)
        XCTAssertEqual(venues.first?.name, "Delegated Club")
    }

    func testRemoteSourceDecodesValidVenueJSON() async throws {
        let networkClient = StubNetworkClient(
            result: .success((validVenueData(name: "Remote Club"), try makeHTTPResponse(statusCode: 200)))
        )
        let sut = RemoteVenueDataSource(url: remoteURL, networkClient: networkClient)

        let venues = try await sut.loadVenues()

        XCTAssertEqual(venues.count, 1)
        XCTAssertEqual(venues.first?.name, "Remote Club")
        XCTAssertEqual(networkClient.requestedURLs, [remoteURL])
    }

    func testRemoteSourceFiltersInvalidVenuesThroughCoreDecoder() async throws {
        let data = Data(
            """
            [
              {
                "id": "A8E1F9E4-3C2A-4F3E-9B7D-123456789ABC",
                "name": "Valid Remote Club",
                "type": "club",
                "latitude": 42.6977,
                "longitude": 23.3219
              },
              {
                "id": "A8E1F9E4-3C2A-4F3E-9B7D-123456789ABD",
                "name": "",
                "type": "bar",
                "latitude": 999,
                "longitude": 999
              }
            ]
            """.utf8
        )
        let sut = RemoteVenueDataSource(
            url: remoteURL,
            networkClient: StubNetworkClient(result: .success((data, try makeHTTPResponse(statusCode: 200))))
        )

        let venues = try await sut.loadVenues()

        XCTAssertEqual(venues.count, 1)
        XCTAssertEqual(venues.first?.name, "Valid Remote Club")
    }

    func testRemoteSourceFailsOnInvalidResponse() async throws {
        let response = URLResponse(url: remoteURL, mimeType: nil, expectedContentLength: 0, textEncodingName: nil)
        let sut = RemoteVenueDataSource(
            url: remoteURL,
            networkClient: StubNetworkClient(result: .success((validVenueData(), response)))
        )

        await assertVenueDataSourceError(.invalidResponse) {
            _ = try await sut.loadVenues()
        }
    }

    func testRemoteSourceFailsOnNonSuccessStatus() async throws {
        let sut = RemoteVenueDataSource(
            url: remoteURL,
            networkClient: StubNetworkClient(
                result: .success((validVenueData(), try makeHTTPResponse(statusCode: 503)))
            )
        )

        await assertVenueDataSourceError(.nonSuccessStatus(503)) {
            _ = try await sut.loadVenues()
        }
    }

    func testRemoteSourceFailsOnEmptyData() async throws {
        let sut = RemoteVenueDataSource(
            url: remoteURL,
            networkClient: StubNetworkClient(
                result: .success((Data(), try makeHTTPResponse(statusCode: 200)))
            )
        )

        await assertVenueDataSourceError(.emptyData) {
            _ = try await sut.loadVenues()
        }
    }

    func testRemoteSourceFailsOnInvalidData() async throws {
        let sut = RemoteVenueDataSource(
            url: remoteURL,
            networkClient: StubNetworkClient(
                result: .success((Data("{bad-json}".utf8), try makeHTTPResponse(statusCode: 200)))
            )
        )

        await assertVenueDataSourceError(.decodingFailure) {
            _ = try await sut.loadVenues()
        }
    }

    func testRemoteSourceMapsNetworkFailure() async {
        let sut = RemoteVenueDataSource(
            url: remoteURL,
            networkClient: StubNetworkClient(result: .failure(URLError(.notConnectedToInternet)))
        )

        do {
            _ = try await sut.loadVenues()
            XCTFail("Expected network failure.")
        } catch let error as VenueDataSourceError {
            guard case .networkFailure = error else {
                XCTFail("Expected networkFailure, got \(error).")
                return
            }
        } catch {
            XCTFail("Expected VenueDataSourceError, got \(error).")
        }
    }

    func testRemoteSourceRethrowsCancellation() async {
        let sut = RemoteVenueDataSource(
            url: remoteURL,
            networkClient: StubNetworkClient(result: .failure(CancellationError()))
        )

        do {
            _ = try await sut.loadVenues()
            XCTFail("Expected cancellation.")
        } catch is CancellationError {
            return
        } catch {
            XCTFail("Expected CancellationError, got \(error).")
        }
    }

    func testRemoteSourceRethrowsURLSessionCancellation() async throws {
        let sut = RemoteVenueDataSource(
            url: remoteURL,
            networkClient: StubNetworkClient(result: .failure(URLError(.cancelled)))
        )
        do {
            _ = try await sut.loadVenues()
            XCTFail("Expected CancellationError")
        } catch is CancellationError {
            // URLSession uses URLError.cancelled; callers need structured cancellation.
        }
    }

    func testCancelledLocalLoadDoesNotReturnSuccessfulData() async {
        let sut = LocalVenueDataSource(repository: StubLocalRepository(result: .success([makeVenue(name: "Local")])))
        let task = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            return try await sut.loadVenues()
        }
        do {
            _ = try await task.value
            XCTFail("Cancelled load returned data")
        } catch is CancellationError {
            // Cancellation must survive the detached local repository work.
        } catch {
            XCTFail("Expected CancellationError, got \(error)")
        }
    }

    func testVenueDataSourceErrorDescriptionsAreLocalizedForUserDisplay() {
        XCTAssertEqual(
            VenueDataSourceError.local(.missingResource).errorDescription,
            "Локалният файл venues.json не е намерен."
        )
        XCTAssertEqual(
            VenueDataSourceError.invalidResponse.errorDescription,
            "Отдалеченият източник върна невалиден отговор."
        )
        XCTAssertEqual(
            VenueDataSourceError.nonSuccessStatus(503).errorDescription,
            "Отдалеченият източник върна HTTP 503."
        )
        XCTAssertEqual(
            VenueDataSourceError.emptyData.errorDescription,
            "Отдалеченият източник върна празни данни."
        )
        XCTAssertEqual(
            VenueDataSourceError.decodingFailure.errorDescription,
            "Отдалечените данни за местата не могат да бъдат прочетени."
        )
        XCTAssertEqual(
            VenueDataSourceError.networkFailure("offline").errorDescription,
            "Заявката към отдалечения източник не успя: offline"
        )
    }

    private func assertVenueDataSourceError(
        _ expected: VenueDataSourceError,
        operation: () async throws -> Void,
        file: StaticString = #filePath,
        line: UInt = #line
    ) async {
        do {
            try await operation()
            XCTFail("Expected \(expected).", file: file, line: line)
        } catch let error as VenueDataSourceError {
            XCTAssertEqual(error, expected, file: file, line: line)
        } catch {
            XCTFail("Expected VenueDataSourceError, got \(error).", file: file, line: line)
        }
    }

    private func makeHTTPResponse(
        statusCode: Int,
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws -> HTTPURLResponse {
        try XCTUnwrap(
            HTTPURLResponse(url: remoteURL, statusCode: statusCode, httpVersion: "HTTP/1.1", headerFields: nil),
            file: file,
            line: line
        )
    }

    private func validVenueData(name: String = "Remote Venue") -> Data {
        Data(
            """
            [
              {
                "id": "A8E1F9E4-3C2A-4F3E-9B7D-123456789ABC",
                "name": "\(name)",
                "type": "club",
                "latitude": 42.6977,
                "longitude": 23.3219
              }
            ]
            """.utf8
        )
    }

    private func makeVenue(name: String) -> Venue {
        let id = UUID(uuidString: "A8E1F9E4-3C2A-4F3E-9B7D-123456789ABC") ?? UUID()
        return Venue(
            id: id,
            name: name,
            type: .club,
            latitude: 42.6977,
            longitude: 23.3219
        )
    }
}

private struct StubLocalRepository: VenueRepositoryProtocol {
    let result: Result<[Venue], LocalVenueRepositoryError>

    func loadVenues() throws -> [Venue] {
        try result.get()
    }
}

private final class ThreadCapturingLocalRepository: VenueRepositoryProtocol {
    private let result: Result<[Venue], LocalVenueRepositoryError>
    private let threadObservation = OSAllocatedUnfairLock<Bool?>(initialState: nil)

    var didLoadOnMainThread: Bool? { threadObservation.withLock { $0 } }

    init(result: Result<[Venue], LocalVenueRepositoryError>) {
        self.result = result
    }

    func loadVenues() throws -> [Venue] {
        threadObservation.withLock { $0 = Thread.isMainThread }
        return try result.get()
    }
}

private final class StubVenueDataSource: VenueDataSource {
    private let result: Result<[Venue], Error>
    private(set) var loadCount = 0

    init(result: Result<[Venue], Error>) {
        self.result = result
    }

    func loadVenues() async throws -> [Venue] {
        loadCount += 1
        return try result.get()
    }
}

private final class StubNetworkClient: VenueNetworkClient {
    let result: Result<(Data, URLResponse), Error>
    private(set) var requestedURLs: [URL] = []

    init(result: Result<(Data, URLResponse), Error>) {
        self.result = result
    }

    func data(from url: URL) async throws -> (Data, URLResponse) {
        requestedURLs.append(url)
        return try result.get()
    }
}

extension VenueDataSourceTests {
    func testRemoteOriginPolicy() throws {
        let origin = try XCTUnwrap(URL(string: "https://example.test/venues"))
        for candidate in ["http://example.test/", "https://elsewhere.test/", "https://example.test:8443/", "https://user@example.test/"] {
            XCTAssertFalse(CatalogueHTTPClient.permitsRedirect(from: origin, to: try XCTUnwrap(URL(string: candidate))))
        }
        XCTAssertTrue(CatalogueHTTPClient.permitsRedirect(from: origin, to: try XCTUnwrap(URL(string: "https://EXAMPLE.test:443/new"))))
    }

    func testInsecureURLRejectedBeforeRequest() async throws {
        let client = StubNetworkClient(result: .failure(URLError(.unsupportedURL)))
        let url = try XCTUnwrap(URL(string: "http://example.test/venues"))
        await assertVenueDataSourceError(.invalidResponse) {
            _ = try await RemoteVenueDataSource(url: url, networkClient: client).loadVenues()
        }
        XCTAssertTrue(client.requestedURLs.isEmpty)
    }
}

private final class FixtureURLProtocol: URLProtocol {
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}

    override func startLoading() {
        guard let url = request.url else { return }
        let limit = VenueRepositoryCore.maximumBytes
        let largeHeader = url.lastPathComponent == "header"
        let largeBody = url.lastPathComponent == "stream"
        let status = url.lastPathComponent == "offline" ? 503 : 200
        let headers = largeHeader ? ["Content-Length": String(limit + 1)] : [:]
        guard let response = HTTPURLResponse(url: url, statusCode: status, httpVersion: "HTTP/1.1", headerFields: headers) else { return }
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: largeBody ? Data(repeating: 32, count: limit + 1) : Data("ok".utf8))
        client?.urlProtocolDidFinishLoading(self)
    }
}

extension VenueDataSourceTests {
    func testRealTransportWithIsolatedURLProtocol() async throws {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [FixtureURLProtocol.self]
        let client = CatalogueHTTPClient(configuration: config)
        let base = try XCTUnwrap(URL(string: "https://catalog.test"))
        let (body, _) = try await client.data(from: base.appendingPathComponent("small"))
        XCTAssertEqual(String(decoding: body, as: UTF8.self), "ok")
        for path in ["header", "stream"] {
            await assertVenueDataSourceError(.invalidResponse) {
                _ = try await client.data(from: base.appendingPathComponent(path))
            }
        }
        await assertVenueDataSourceError(.nonSuccessStatus(503)) {
            _ = try await client.data(from: base.appendingPathComponent("offline"))
        }
    }
}
