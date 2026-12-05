import Foundation

public enum VenueRepositoryCoreError: Error, Equatable {
    case invalidJSON
    case noValidVenues
}

public struct VenueRepositoryCore: Sendable {
    // The bundled catalogue is a few KiB; leave room for a city-scale catalogue.
    public static let maximumBytes = 1_048_576
    public static let maximumRecords = 4096

    public init() {}

    public func decode(from data: Data) throws -> [Venue] {
        guard data.count <= Self.maximumBytes else { throw VenueRepositoryCoreError.invalidJSON }
        let venues: [Venue]
        do {
            venues = try JSONDecoder().decode([Venue].self, from: data)
        } catch {
            throw VenueRepositoryCoreError.invalidJSON
        }

        guard venues.count <= Self.maximumRecords else { throw VenueRepositoryCoreError.invalidJSON }
        let valid = venues.filter(\.isValid)
        guard !valid.isEmpty else { throw VenueRepositoryCoreError.noValidVenues }
        // Duplicate identities are unsafe for SwiftUI ForEach and persisted favorites.
        guard Set(valid.map(\.id)).count == valid.count else { throw VenueRepositoryCoreError.invalidJSON }
        return valid
    }
}
