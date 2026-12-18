import Foundation

/// A night is named after its starting day. The axis has 45 local clock positions.
public struct SofiaNight: Sendable, Equatable {
    public static var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Sofia") ?? .gmt
        return calendar
    }

    public let startDay: Date
    public let instant: Date
    public let minute: Int
    public let weekday: VenueSchedule.Day

    public init(now: Date) {
        let calendar = Self.calendar
        let today = calendar.startOfDay(for: now)
        let clock = calendar.component(.hour, from: now) * 60 + calendar.component(.minute, from: now)
        let afterMidnight = clock <= 360
        let start = afterMidnight ? (calendar.date(byAdding: .day, value: -1, to: today) ?? today) : today
        startDay = start
        instant = now
        minute = clock + (afterMidnight ? 1440 : 0)
        weekday = VenueSchedule.Day.allCases[(calendar.component(.weekday, from: start) + 5) % 7]
    }

    public var step: Int { min(44, max(0, (minute - 1140) / 15)) }
    public var time: String { String(format: "%02d:%02d", minute / 60 % 24, minute % 60) }
    public var isDaytime: Bool { minute < 1140 }

    public func selecting(_ step: Int) -> SofiaNight {
        let target = 1140 + min(44, max(0, step)) * 15
        return SofiaNight(now: date(at: target))
    }

    /// Missing spring times advance to the next valid time. Repeated times use the first occurrence.
    private func date(at minutes: Int) -> Date {
        let calendar = Self.calendar
        let day = calendar.date(byAdding: .day, value: minutes / 1440, to: startDay) ?? startDay
        return calendar.date(bySettingHour: minutes / 60 % 24, minute: minutes % 60, second: 0,
                             of: day, matchingPolicy: .nextTime, repeatedTimePolicy: .first) ?? day
    }

    public enum Status: Equatable, Sendable {
        case open(until: String, remaining: Int)
        case upcoming(String)
        case closed
        case uncertain(String)

        public var isOpen: Bool {
            if case .open = self { return true }
            return false
        }

        public var label: String {
            switch self {
            case let .open(_, remaining) where remaining <= 45: return "Затваря след \(remaining) мин"
            case let .open(end, _): return "Отворено до \(end)"
            case let .upcoming(start): return "Отваря в \(start)"
            case .closed: return "Затворено по график"
            case let .uncertain(reason): return reason
            }
        }
    }

    public func status(_ schedule: VenueSchedule?) -> Status {
        guard let schedule, schedule.status == .weekly else {
            return .uncertain(schedule?.status.label ?? VenueSchedule.Status.unknown.label)
        }
        guard let hours = schedule.days.first(where: { $0.day == weekday }) else {
            return .uncertain("Няма график за този ден")
        }
        guard let start = hours.opens, let end = hours.closes else { return .closed }
        let interval = "\(start)-\(end)"
        guard let from = VenueCore.hourMinuteTuple(from: interval, at: 0),
              let to = VenueCore.hourMinuteTuple(from: interval, at: 1) else {
            return .uncertain(VenueSchedule.Status.unknown.label)
        }
        let opening = from.h * 60 + from.m
        let closing = to.h * 60 + to.m
        if minute < opening { return .upcoming(start) }
        let limit = closing + (closing < opening ? 1440 : 0)
        guard minute < limit else { return .closed }
        let remaining = Int(ceil(date(at: limit).timeIntervalSince(instant) / 60))
        return .open(until: end, remaining: max(1, remaining))
    }
}
