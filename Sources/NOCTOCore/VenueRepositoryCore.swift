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

    public func decode(from data: Data, editorialCount: Int? = nil) throws -> [Venue] {
        guard data.count <= Self.maximumBytes else { throw VenueRepositoryCoreError.invalidJSON }
        let venues: [Venue]
        do {
            venues = try JSONDecoder().decode([Venue].self, from: data)
        } catch {
            throw VenueRepositoryCoreError.invalidJSON
        }

        guard venues.count <= Self.maximumRecords else { throw VenueRepositoryCoreError.invalidJSON }
        let valid = venues.filter(\.isValid)
        if let editorialCount {
            guard valid.count == venues.count, valid.count == editorialCount,
                  valid.allSatisfy({ $0.editorial != nil }) else {
                throw VenueRepositoryCoreError.invalidJSON
            }
        } else if venues.contains(where: { $0.editorial != nil }) {
            guard valid.count == venues.count, valid.allSatisfy({ $0.editorial != nil }) else {
                throw VenueRepositoryCoreError.invalidJSON
            }
        }
        guard !valid.isEmpty else { throw VenueRepositoryCoreError.noValidVenues }
        // Duplicate identities are unsafe for SwiftUI ForEach and persisted favorites.
        guard Set(valid.map(\.id)).count == valid.count else { throw VenueRepositoryCoreError.invalidJSON }
        return valid
    }
}
