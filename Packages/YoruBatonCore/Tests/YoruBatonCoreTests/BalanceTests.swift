import XCTest
@testable import YoruBatonCore

final class BalanceTests: XCTestCase {
    private func planner() -> ShiftPlanner {
        ShiftPlanner(schedule: .standard, calendar: calendar)
    }

    func testSevenDayDutyFromSchedule() {
        let now = date(2026, 11, 28, 12, 0)
        let window = BalanceCalculator.window(days: 7, endingAt: now, calendar: calendar)
        XCTAssertEqual(window.start, date(2026, 11, 22, 0, 0))
        XCTAssertEqual(window.end, now)

        let summary = BalanceCalculator.summarize(
            planner: planner(),
            records: RecordBook(),
            window: window,
            now: now
        )
        XCTAssertEqual(summary.first.dutyMinutes, 1920)
        XCTAssertEqual(summary.second.dutyMinutes, 2100)
        XCTAssertEqual(summary.sharedMinutes, 5340)
        XCTAssertEqual(summary.dutyMinutes, 4020)
        XCTAssertEqual(summary.dutyShare(of: .first), 1920.0 / 4020.0, accuracy: 0.0001)
        XCTAssertEqual(summary.dutyGapPoints, -4)
    }

    func testThirtyDayWindow() {
        let now = date(2026, 11, 28, 12, 0)
        let window = BalanceCalculator.window(days: 30, endingAt: now, calendar: calendar)
        XCTAssertEqual(window.start, date(2026, 10, 30, 0, 0))
    }

    func testSleepIsClippedToWindow() {
        let now = date(2026, 11, 28, 12, 0)
        let window = BalanceCalculator.window(days: 7, endingAt: now, calendar: calendar)
        let records = RecordBook(sleeps: [
            SleepRecord(
                owner: .first,
                start: date(2026, 11, 21, 22, 0),
                end: date(2026, 11, 22, 1, 0)
            ),
        ])
        let summary = BalanceCalculator.summarize(
            planner: planner(),
            records: records,
            window: window,
            now: now
        )
        XCTAssertEqual(summary.first.sleepMinutes, 60)
    }

    func testActiveSleepCountsUntilNow() {
        let now = date(2026, 11, 28, 12, 0)
        let window = BalanceCalculator.window(days: 7, endingAt: now, calendar: calendar)
        let records = RecordBook(sleeps: [
            SleepRecord(owner: .second, start: date(2026, 11, 28, 10, 0)),
        ])
        let summary = BalanceCalculator.summarize(
            planner: planner(),
            records: records,
            window: window,
            now: now
        )
        XCTAssertEqual(summary.second.sleepMinutes, 120)
        XCTAssertEqual(summary.second.longestSleepMinutes, 120)
    }

    func testDeletedSleepIsIgnored() {
        let now = date(2026, 11, 28, 12, 0)
        let window = BalanceCalculator.window(days: 7, endingAt: now, calendar: calendar)
        let records = RecordBook(sleeps: [
            SleepRecord(
                owner: .first,
                start: date(2026, 11, 27, 22, 0),
                end: date(2026, 11, 28, 2, 0),
                isDeleted: true
            ),
        ])
        let summary = BalanceCalculator.summarize(
            planner: planner(),
            records: records,
            window: window,
            now: now
        )
        XCTAssertEqual(summary.first.sleepMinutes, 0)
    }

    func testLongestSleepKeepsLongestRecord() {
        let now = date(2026, 11, 28, 12, 0)
        let window = BalanceCalculator.window(days: 7, endingAt: now, calendar: calendar)
        let records = RecordBook(sleeps: [
            SleepRecord(owner: .first, start: date(2026, 11, 25, 22, 0), end: date(2026, 11, 26, 1, 0)),
            SleepRecord(owner: .first, start: date(2026, 11, 26, 23, 0), end: date(2026, 11, 27, 5, 30)),
        ])
        let summary = BalanceCalculator.summarize(
            planner: planner(),
            records: records,
            window: window,
            now: now
        )
        XCTAssertEqual(summary.first.longestSleepMinutes, 390)
        XCTAssertEqual(summary.first.sleepMinutes, 180 + 390)
    }

    func testFreeDaysCountedInsideWindow() {
        let now = date(2026, 11, 28, 12, 0)
        let window = BalanceCalculator.window(days: 7, endingAt: now, calendar: calendar)
        let records = RecordBook(freeDays: [
            FreeDayRecord(owner: .first, day: date(2026, 11, 25)),
            FreeDayRecord(owner: .second, day: date(2026, 11, 27)),
            FreeDayRecord(owner: .first, day: date(2026, 11, 26), isDeleted: true),
            FreeDayRecord(owner: .second, day: date(2026, 10, 1)),
        ])
        let summary = BalanceCalculator.summarize(
            planner: planner(),
            records: records,
            window: window,
            now: now
        )
        XCTAssertEqual(summary.first.freeDays, 1)
        XCTAssertEqual(summary.second.freeDays, 1)
        XCTAssertEqual(summary.freeDayGap, 0)
    }

    func testGapNoteSpeaksOnlyWhenSkewed() {
        let names = ParentNames()
        let even = BalanceSummary(
            window: DateInterval(start: date(2026, 11, 22), end: date(2026, 11, 28)),
            first: ParentBalance(owner: .first, dutyMinutes: 1800, sleepMinutes: 1800, freeDays: 1, longestSleepMinutes: 300),
            second: ParentBalance(owner: .second, dutyMinutes: 1800, sleepMinutes: 1800, freeDays: 1, longestSleepMinutes: 300),
            sharedMinutes: 5000
        )
        XCTAssertNil(even.gapNote(names: names))

        let skewed = BalanceSummary(
            window: DateInterval(start: date(2026, 11, 22), end: date(2026, 11, 28)),
            first: ParentBalance(owner: .first, dutyMinutes: 2700, sleepMinutes: 900, freeDays: 0, longestSleepMinutes: 240),
            second: ParentBalance(owner: .second, dutyMinutes: 900, sleepMinutes: 2400, freeDays: 2, longestSleepMinutes: 420),
            sharedMinutes: 3000
        )
        XCTAssertNotNil(skewed.gapNote(names: names))
        XCTAssertEqual(skewed.dutyGapPoints, 50)
    }

    func testWindowWithoutDutyDoesNotDivideByZero() {
        let now = date(2026, 11, 28, 12, 0)
        let window = DateInterval(start: date(2026, 11, 28, 11, 0), end: now)
        let summary = BalanceCalculator.summarize(
            planner: planner(),
            records: RecordBook(),
            window: window,
            now: now
        )
        XCTAssertEqual(summary.dutyShare(of: .first), 0.5)
    }
}
