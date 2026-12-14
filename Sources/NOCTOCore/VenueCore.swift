import Foundation
import CoreLocation

public struct VenueCore: Codable, Equatable, Identifiable, Sendable {
    public enum VenueType: String, Codable, CaseIterable, Sendable {
        case club
        case bar
        case lounge
        case event
        case other
    }

    public let id: UUID
    public let name: String
    public let imageName: String
    public let type: VenueType
    public let description: String
    public let latitude: Double
    public let longitude: Double
    public let address: String
    public let workingHours: String
    public let editorial: VenueEditorial?

    public init(
        id: UUID,
        name: String,
        imageName: String = "",
        type: VenueType,
        description: String = "",
        latitude: Double,
        longitude: Double,
        address: String = "",
        workingHours: String = "",
        editorial: VenueEditorial? = nil
    ) {
        self.id = id
        self.name = name
        self.imageName = imageName
        self.type = type
        self.description = description
        self.latitude = latitude
        self.longitude = longitude
        self.address = address
        self.workingHours = workingHours
        self.editorial = editorial
    }

    public var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }

    public var isValid: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
            (-90.0...90.0).contains(latitude) &&
            (-180.0...180.0).contains(longitude) && isValidEditorial
    }

    private var isValidEditorial: Bool {
        guard let editorial else { return true }
        return editorial.isValid && workingHours.isEmpty &&
            (42.54...42.84).contains(latitude) &&
            (23.14...23.57).contains(longitude) &&
            !address.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
            !description.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
            (editorial.photo == .fallback ? imageName.isEmpty : !imageName.isEmpty)
    }

    public var scheduleLabel: String {
        editorial?.schedule.status.label ?? "Работно време: \(workingHours)"
    }

    public var isMapVisible: Bool { editorial?.pin != .hidden }

    public var signalLabel: String {
        if let editorial { return editorial.schedule.status.label }

        if type == .club, let closingTime = Self.normalizedTime(from: workingHours, at: 1) {
            return Self.clampedLabel("Клуб · До \(closingTime)")
        }

        if let openingTime = Self.normalizedTime(from: workingHours, at: 0) {
            return Self.clampedLabel("Най-силно след \(openingTime)")
        }

        return Self.fallbackLabel(for: type)
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case name
        case imageName
        case type
        case description
        case latitude
        case longitude
        case address
        case workingHours
        case editorial
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        name = try container.decode(String.self, forKey: .name)
        imageName = try container.decodeIfPresent(String.self, forKey: .imageName) ?? ""
        type = try container.decode(VenueType.self, forKey: .type)
        description = try container.decodeIfPresent(String.self, forKey: .description) ?? ""
        latitude = try container.decode(Double.self, forKey: .latitude)
        longitude = try container.decode(Double.self, forKey: .longitude)
        address = try container.decodeIfPresent(String.self, forKey: .address) ?? ""
        workingHours = try container.decodeIfPresent(String.self, forKey: .workingHours) ?? ""
        editorial = try container.decodeIfPresent(VenueEditorial.self, forKey: .editorial)
    }

    private static func fallbackLabel(for type: VenueType) -> String {
        switch type {
        case .club: return "Клуб късна вълна"
        case .bar: return "Бар вечерен ритъм"
        case .lounge: return "Лаундж късен флоу"
        case .event: return "Събитие тази вечер"
        case .other: return "Нощен сигнал"
        }
    }

    private static func clampedLabel(_ label: String) -> String {
        guard label.count > 30 else { return label }
        return String(label.prefix(30))
    }

    public static func hourMinuteTuple(from workingHours: String, at index: Int) -> (h: Int, m: Int)? {
        let parts = workingHours.split(separator: "-", omittingEmptySubsequences: false)
        guard parts.count == 2, (0...1).contains(index),
              let opening = parsedTime(parts[0]), let closing = parsedTime(parts[1])
        else { return nil }
        return index == 0 ? opening : closing
    }

    private static func parsedTime(_ value: Substring) -> (h: Int, m: Int)? {
        let parts = value.trimmingCharacters(in: .whitespacesAndNewlines)
            .split(separator: ":", omittingEmptySubsequences: false)
        guard parts.count == 2,
              let hour = Int(parts[0]), let minute = Int(parts[1]),
              (0...23).contains(hour), (0...59).contains(minute)
        else { return nil }
        return (h: hour, m: minute)
    }

    private static func normalizedTime(from workingHours: String, at index: Int) -> String? {
        guard let tuple = hourMinuteTuple(from: workingHours, at: index) else { return nil }
        return String(format: "%02d:%02d", tuple.h, tuple.m)
    }
}

public typealias Venue = VenueCore
