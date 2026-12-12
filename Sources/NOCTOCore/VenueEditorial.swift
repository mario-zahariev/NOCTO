import Foundation

public struct VenueEditorial: Codable, Equatable {
    public struct Schedule: Codable, Equatable {
        public enum Status: String, Codable {
            case weekly, events, conflicting, unknown

            public var label: String {
                switch self {
                case .weekly: return "Публикуван седмичен график"
                case .events: return "По програма"
                case .conflicting: return "Графикът се разминава"
                case .unknown: return "Работното време не е потвърдено"
                }
            }
        }

        public enum Day: String, Codable, CaseIterable {
            case mon, tue, wed, thu, fri, sat, sun

            public var shortLabel: String {
                switch self {
                case .mon: return "Пон"
                case .tue: return "Вт"
                case .wed: return "Ср"
                case .thu: return "Чет"
                case .fri: return "Пет"
                case .sat: return "Съб"
                case .sun: return "Нед"
                }
            }
        }

        public struct DayHours: Codable, Equatable, Identifiable {
            public let day: Day
            public let opens: String?
            public let closes: String?
            public var id: Day { day }

            public var display: String? {
                guard let opens, let closes else { return "Почивен ден" }
                guard let interval = VenueCore.hourMinuteTuple(from: "\(opens)-\(closes)", at: 0),
                      let end = VenueCore.hourMinuteTuple(from: "\(opens)-\(closes)", at: 1) else { return nil }
                let nextDay = (end.h, end.m) < (interval.h, interval.m)
                let suffix = nextDay ? " (+1 ден)" : ""
                return "\(opens)–\(closes)\(suffix)"
            }

            var isValid: Bool {
                switch (opens, closes) {
                case (nil, nil): return true
                case let (start?, end?):
                    return start != end && [start, end].allSatisfy {
                        $0.range(of: "^(?:[01][0-9]|2[0-3]):[0-5][0-9]$", options: .regularExpression)
                            == $0.startIndex..<$0.endIndex
                    }
                default: return false
                }
            }
        }

        public let status: Status
        public let timeZone: String
        public let days: [DayHours]

        var isValid: Bool {
            timeZone == "Europe/Sofia" &&
                (status == .weekly ? !days.isEmpty : days.isEmpty) &&
                Set(days.map(\.day)).count == days.count &&
                days.allSatisfy(\.isValid)
        }
    }

    public enum Pin: String, Codable {
        case venue, area, hidden
    }

    public enum Photo: String, Codable {
        case fallback, licensed
    }

    public let schedule: Schedule
    public let sourceURL: String
    public let scheduleSourceURL: String?
    public let area: String
    public let music: String
    public let pin: Pin
    public let entranceHint: String?
    public let photo: Photo

    public var source: URL? { Self.checkedURL(sourceURL) }
    public var scheduleSource: URL? { scheduleSourceURL.flatMap(Self.checkedURL) }

    var isValid: Bool {
        !area.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
            !music.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
            source != nil && schedule.isValid &&
            (schedule.status == .weekly ? scheduleSource != nil : scheduleSourceURL == nil)
    }

    private static func checkedURL(_ value: String) -> URL? {
        guard value.hasPrefix("https://"),
              let components = URLComponents(string: value),
              let host = components.host, !host.isEmpty,
              components.user == nil, components.password == nil,
              !value.dropFirst(8).prefix(while: { !"/?#".contains($0) }).contains("%") else { return nil }
        return components.url
    }
}
