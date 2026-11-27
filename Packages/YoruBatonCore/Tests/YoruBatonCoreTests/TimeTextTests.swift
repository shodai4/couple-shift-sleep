import XCTest
@testable import YoruBatonCore

final class TimeTextTests: XCTestCase {
    func testMinutesLabel() {
        XCTAssertEqual(TimeText.minutesLabel(0), "0分")
        XCTAssertEqual(TimeText.minutesLabel(45), "45分")
        XCTAssertEqual(TimeText.minutesLabel(60), "1時間")
        XCTAssertEqual(TimeText.minutesLabel(90), "1時間30分")
        XCTAssertEqual(TimeText.minutesLabel(300), "5時間")
        XCTAssertEqual(TimeText.minutesLabel(-10), "0分")
    }

    func testCountdown() {
        XCTAssertEqual(TimeText.countdown(0), "まもなく")
        XCTAssertEqual(TimeText.countdown(20), "まもなく")
        XCTAssertEqual(TimeText.countdown(31), "1分")
        XCTAssertEqual(TimeText.countdown(59), "1分")
        XCTAssertEqual(TimeText.countdown(60), "1分")
        XCTAssertEqual(TimeText.countdown(600), "10分")
        XCTAssertEqual(TimeText.countdown(3600), "1時間")
        XCTAssertEqual(TimeText.countdown(9000), "2時間30分")
        XCTAssertEqual(TimeText.countdown(86400), "24時間")
    }

    func testClock() {
        XCTAssertEqual(TimeText.clock(minuteOfDay: 0), "00:00")
        XCTAssertEqual(TimeText.clock(minuteOfDay: 125), "02:05")
        XCTAssertEqual(TimeText.clock(minuteOfDay: 1260), "21:00")
        XCTAssertEqual(TimeText.clock(minuteOfDay: 1500), "01:00")
        XCTAssertEqual(TimeText.clock(date(2026, 11, 28, 2, 0), calendar: calendar), "02:00")
    }

    func testDigits() {
        XCTAssertEqual(TimeText.digits(0), "0:00")
        XCTAssertEqual(TimeText.digits(125), "2:05")
        XCTAssertEqual(TimeText.digits(3600), "1:00")
    }

    func testDayLabels() {
        XCTAssertEqual(TimeText.dayLabel(date(2026, 11, 28, 12, 0), calendar: calendar), "11月28日（土）")
        XCTAssertEqual(TimeText.shortDay(date(2026, 11, 28, 12, 0), calendar: calendar), "28日")
        XCTAssertEqual(
            TimeText.relativeDay(date(2026, 11, 27, 22, 0), now: date(2026, 11, 28, 12, 0), calendar: calendar),
            "昨日"
        )
        XCTAssertEqual(
            TimeText.relativeDay(date(2026, 11, 28, 2, 0), now: date(2026, 11, 28, 12, 0), calendar: calendar),
            "今日"
        )
    }

    func testStampAndAgo() {
        let now = date(2026, 11, 28, 12, 0)
        XCTAssertEqual(TimeText.stamp(date(2026, 11, 28, 2, 45), now: now, calendar: calendar), "02:45")
        XCTAssertEqual(TimeText.stamp(date(2026, 11, 27, 23, 10), now: now, calendar: calendar), "昨日 23:10")
        XCTAssertEqual(TimeText.stamp(date(2026, 11, 26, 21, 0), now: now, calendar: calendar), "11月26日 21:00")
        XCTAssertEqual(TimeText.ago(date(2026, 11, 28, 11, 37), now: now, calendar: calendar), "23分前")
        XCTAssertEqual(TimeText.ago(date(2026, 11, 28, 9, 0), now: now, calendar: calendar), "3時間前")
        XCTAssertEqual(TimeText.ago(date(2026, 11, 27, 22, 0), now: now, calendar: calendar), "昨日")
    }

    func testWeekdaySymbol() {
        XCTAssertEqual(TimeText.weekdaySymbol(1), "日")
        XCTAssertEqual(TimeText.weekdaySymbol(6), "金")
        XCTAssertEqual(TimeText.weekdaySymbol(nil), "")
    }

    func testNamesAndLabels() {
        let names = ParentNames()
        XCTAssertEqual(names.dutyLabel(.first), "パパの番")
        XCTAssertEqual(names.dutyLabel(.second), "ママの番")
        XCTAssertEqual(names.dutyLabel(.both), "ふたりで")
        XCTAssertEqual(names.shortLabel(.first), "パパ番")
        XCTAssertEqual(names.name(.both), "ふたり")

        let custom = ParentNames(first: " とうさん ", second: "")
        XCTAssertEqual(custom.first, "とうさん")
        XCTAssertEqual(custom.second, "ママ")
        XCTAssertEqual(ParentNames(first: String(repeating: "あ", count: 12), second: "母").first.count, 8)
    }
}
