import Foundation
import NOCTOCore

enum VenueDataSourceError: LocalizedError, Equatable {
    case local(LocalVenueRepositoryError)
    case invalidResponse
    case nonSuccessStatus(Int)
    case emptyData
    case decodingFailure
    case networkFailure(String)

    var errorDescription: String? {
        switch self {
        case .local(let error):
            switch error {
            case .missingResource:
                return "Локалният файл venues.json не е намерен."
            case .invalidData:
                return "Локалният venues.json е празен или невалиден."
            case .decodingFailure:
                return "Данните за местата не могат да бъдат прочетени."
            case .noValidVenues:
                return "Не са намерени валидни места след проверка."
            }
        case .invalidResponse:
            return "Отдалеченият източник върна невалиден отговор."
        case .nonSuccessStatus(let statusCode):
            return "Отдалеченият източник върна HTTP \(statusCode)."
        case .emptyData:
            return "Отдалеченият източник върна празни данни."
        case .decodingFailure:
            return "Отдалечените данни за местата не могат да бъдат прочетени."
        case .networkFailure(let reason):
            return "Заявката към отдалечения източник не успя: \(reason)"
        }
    }
}

protocol VenueDataSource {
    func loadVenues() async throws -> [Venue]
}

protocol VenueNetworkClient {
    func data(from url: URL) async throws -> (Data, URLResponse)
}

final class CatalogueHTTPClient: NSObject, VenueNetworkClient, URLSessionTaskDelegate {
    private let session: URLSession

    init(configuration config: URLSessionConfiguration = .ephemeral) {
        config.httpShouldSetCookies = false
        config.urlCredentialStorage = nil
        config.urlCache = nil
        config.timeoutIntervalForRequest = 15
        config.timeoutIntervalForResource = 30
        session = URLSession(configuration: config)
        super.init()
    }

    static func permits(_ url: URL) -> Bool {
        url.scheme?.lowercased() == "https" && url.host?.isEmpty == false && url.user == nil && url.password == nil
    }

    static func permitsRedirect(from original: URL, to destination: URL) -> Bool {
        permits(original) && permits(destination) &&
            original.host?.lowercased() == destination.host?.lowercased() &&
            (original.port ?? 443) == (destination.port ?? 443)
    }

    func urlSession(
        _ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void
    ) {
        guard let original = task.originalRequest?.url, let next = request.url,
              Self.permitsRedirect(from: original, to: next) else {
            completionHandler(nil)
            return
        }
        completionHandler(request)
    }

    func data(from url: URL) async throws -> (Data, URLResponse) {
        guard Self.permits(url) else { throw VenueDataSourceError.invalidResponse }
        let (bytes, response) = try await session.bytes(for: URLRequest(url: url), delegate: self)
        defer { bytes.task.cancel() }
        guard let http = response as? HTTPURLResponse else { throw VenueDataSourceError.invalidResponse }
        guard (200..<300).contains(http.statusCode) else { throw VenueDataSourceError.nonSuccessStatus(http.statusCode) }
        guard http.expectedContentLength <= VenueRepositoryCore.maximumBytes else { throw VenueDataSourceError.invalidResponse }
        var body = Data()
        for try await byte in bytes {
            guard body.count < VenueRepositoryCore.maximumBytes else { throw VenueDataSourceError.invalidResponse }
            body.append(byte)
        }
        return (body, response)
    }
}

struct LocalVenueDataSource: VenueDataSource {
    private let repository: any VenueRepositoryProtocol

    init(repository: any VenueRepositoryProtocol = LocalVenueRepository(editorialCount: 50)) {
        self.repository = repository
    }

    func loadVenues() async throws -> [Venue] {
        let repository = repository
        let task = Task.detached(priority: .userInitiated) {
            do {
                try Task.checkCancellation()
                let venues = try repository.loadVenues()
                try Task.checkCancellation()
                return venues
            } catch let error as LocalVenueRepositoryError {
                throw VenueDataSourceError.local(error)
            }
        }

        return try await withTaskCancellationHandler {
            let venues = try await task.value
            try Task.checkCancellation()
            return venues
        } onCancel: {
            task.cancel()
        }
    }
}

struct RemoteVenueDataSource: VenueDataSource {
    private let url: URL
    private let networkClient: any VenueNetworkClient
    private let decoder: VenueRepositoryCore

    init(
        url: URL,
        networkClient: any VenueNetworkClient = CatalogueHTTPClient(),
        decoder: VenueRepositoryCore = VenueRepositoryCore()
    ) {
        self.url = url
        self.networkClient = networkClient
        self.decoder = decoder
    }

    func loadVenues() async throws -> [Venue] {
        let data: Data
        let response: URLResponse

        do {
            try Task.checkCancellation()
            guard CatalogueHTTPClient.permits(url) else { throw VenueDataSourceError.invalidResponse }
            (data, response) = try await networkClient.data(from: url)
            try Task.checkCancellation()
        } catch let error as URLError where error.code == .cancelled {
            throw CancellationError()
        } catch let error as CancellationError {
            throw error
        } catch let error as VenueDataSourceError {
            throw error
        } catch {
            throw VenueDataSourceError.networkFailure("Провери връзката си.")
        }

        guard let httpResponse = response as? HTTPURLResponse else {
            throw VenueDataSourceError.invalidResponse
        }

        guard (200..<300).contains(httpResponse.statusCode) else {
            throw VenueDataSourceError.nonSuccessStatus(httpResponse.statusCode)
        }

        guard !data.isEmpty else {
            throw VenueDataSourceError.emptyData
        }

        do {
            return try decoder.decode(from: data)
        } catch {
            throw VenueDataSourceError.decodingFailure
        }
    }
}
