import XCTest
@testable import NOCTOCore

final class SofiaNightTests: XCTestCase {
    private func night(_ day: Int, month: Int = 1, hour: Int = 20) throws -> SofiaNight {
        let date = try XCTUnwrap(SofiaNight.calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour)))
        return SofiaNight(now: date)
    }

    func testAxisAndBoundaries() throws {
        let friday = try night(9)
        XCTAssertEqual(friday.weekday, .fri)
        XCTAssertEqual(friday.selecting(-1).time, "19:00")
        XCTAssertEqual(friday.selecting(20).time, "00:00")
        XCTAssertEqual(friday.selecting(45).time, "06:00")
        XCTAssertEqual(try night(10, hour: 2).startDay, friday.startDay)
        XCTAssertTrue(try night(10, hour: 12).isDaytime)
        for step in 0...44 {
            let time = friday.selecting(step)
            XCTAssertEqual(time.step, step)
            XCTAssertEqual(time.weekday, .fri)
        }
    }

    func testWeekdayAndUncertainty() throws {
        let schedule = VenueSchedule(status: .weekly, timeZone: "Europe/Sofia", days: [
            .init(day: .thu, opens: "19:00", closes: "02:00"),
            .init(day: .fri, opens: "21:00", closes: "04:00"),
            .init(day: .sat, opens: nil, closes: nil)
        ])
        let friday = try night(9)
        XCTAssertEqual(friday.status(schedule), .upcoming("21:00"))
        XCTAssertTrue(friday.selecting(8).status(schedule).isOpen)
        XCTAssertEqual(friday.selecting(29).status(schedule).label, "Отворено до 04:00")
        XCTAssertEqual(try night(8).selecting(27).status(schedule).label, "Затваря след 15 мин")
        XCTAssertEqual(try night(8).selecting(28).status(schedule), .closed)
        XCTAssertEqual(try night(10).status(schedule), .closed)
        XCTAssertEqual(try night(11).status(schedule), .uncertain("Няма график за този ден"))
        for status in [VenueSchedule.Status.events, .unknown, .conflicting] {
            let uncertain = VenueSchedule(status: status, timeZone: "Europe/Sofia", days: [])
            XCTAssertEqual(friday.status(uncertain), .uncertain(status.label))
        }
        XCTAssertFalse(friday.status(nil).isOpen)
    }

    func testClockChangesInSofia() throws {
        let spring = try night(28, month: 3)
        XCTAssertEqual(spring.selecting(32).time, "04:00")
        let autumn = try night(24, month: 10)
        XCTAssertEqual(autumn.selecting(32).time, "03:00")
        XCTAssertEqual(autumn.selecting(36).instant.timeIntervalSince(autumn.selecting(32).instant), 7200)
    }
}
