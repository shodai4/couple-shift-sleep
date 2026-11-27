import XCTest
@testable import YoruBatonCore

final class ShiftPlannerTests: XCTestCase {
    private func planner() -> ShiftPlanner {
        ShiftPlanner(schedule: .standard, calendar: calendar)
    }

    func testSnapshotDuringFirstHalf() {
        let now = date(2026, 11, 27, 23, 30)
        let snapshot = planner().snapshot(at: now)

        XCTAssertEqual(snapshot.owner, .first)
        XCTAssertEqual(snapshot.currentStart, date(2026, 11, 27, 21, 0))
        XCTAssertEqual(snapshot.currentEnd, date(2026, 11, 28, 2, 0))
        XCTAssertEqual(snapshot.nextOwner, .second)
        XCTAssertEqual(snapshot.nextStart, date(2026, 11, 28, 2, 0))
        XCTAssertEqual(snapshot.remainingSeconds, 9000)
        XCTAssertEqual(snapshot.progress, 0.5, accuracy: 0.0001)
        XCTAssertFalse(snapshot.isOverridden)
    }

    func testSnapshotJustAfterMidnight() {
        let now = date(2026, 11, 28, 0, 30)
        let snapshot = planner().snapshot(at: now)

        XCTAssertEqual(snapshot.owner, .first)
        XCTAssertEqual(snapshot.currentStart, date(2026, 11, 27, 21, 0))
        XCTAssertEqual(snapshot.remainingSeconds, 5400)
    }

    func testSnapshotDuringSecondHalf() {
        let now = date(2026, 11, 28, 3, 0)
        let snapshot = planner().snapshot(at: now)

        XCTAssertEqual(snapshot.owner, .second)
        XCTAssertEqual(snapshot.currentStart, date(2026, 11, 28, 2, 0))
        XCTAssertEqual(snapshot.currentEnd, date(2026, 11, 28, 7, 0))
        XCTAssertEqual(snapshot.nextOwner, .both)
        XCTAssertEqual(snapshot.nextStart, date(2026, 11, 28, 7, 0))
    }

    func testSnapshotDuringSharedDaytime() {
        let now = date(2026, 11, 28, 12, 0)
        let snapshot = planner().snapshot(at: now)

        XCTAssertEqual(snapshot.owner, .both)
        XCTAssertTrue(snapshot.isShared)
        XCTAssertEqual(snapshot.currentEnd, date(2026, 11, 28, 21, 0))
        XCTAssertEqual(snapshot.nextOwner, .first)
        XCTAssertEqual(snapshot.nextStart, date(2026, 11, 28, 21, 0))
    }

    func testSnapshotAtExactHandoffBelongsToIncoming() {
        let snapshot = planner().snapshot(at: date(2026, 11, 28, 2, 0))
        XCTAssertEqual(snapshot.owner, .second)
        XCTAssertEqual(snapshot.remainingSeconds, 5 * 3600)
    }

    func testOccurrencesCoverWindowWithoutGaps() {
        let start = date(2026, 11, 27, 0, 0)
        let end = date(2026, 11, 29, 0, 0)
        let list = planner().occurrences(from: start, to: end)
        XCTAssertFalse(list.isEmpty)

        for index in 1..<list.count {
            XCTAssertEqual(list[index - 1].end, list[index].start)
        }
        XCTAssertEqual(list.first?.start, date(2026, 11, 26, 21, 0))
    }

    func testOverrideMovesDutyForCurrentSegmentOnly() {
        let now = date(2026, 11, 27, 23, 0)
        let override = DutyOverride(
            from: date(2026, 11, 27, 23, 0),
            to: date(2026, 11, 28, 2, 0),
            owner: .second
        )
        let snapshot = planner().snapshot(at: now, overrides: [override])
        XCTAssertEqual(snapshot.owner, .second)
        XCTAssertTrue(snapshot.isOverridden)
        XCTAssertEqual(snapshot.currentEnd, date(2026, 11, 28, 2, 0))

        let after = planner().snapshot(at: date(2026, 11, 28, 2, 0), overrides: [override])
        XCTAssertEqual(after.owner, .second)
        XCTAssertFalse(after.isOverridden)
    }

    func testOverrideSplitsDutyMinutes() {
        let override = DutyOverride(
            from: date(2026, 11, 27, 23, 0),
            to: date(2026, 11, 28, 2, 0),
            owner: .second
        )
        let window = DateInterval(start: date(2026, 11, 27, 21, 0), end: date(2026, 11, 28, 7, 0))
        let list = planner().occurrences(from: window.start, to: window.end, overrides: [override])

        let firstMinutes = list.filter { $0.owner == .first }.reduce(0) { $0 + $1.durationMinutes }
        let secondMinutes = list.filter { $0.owner == .second }.reduce(0) { $0 + $1.durationMinutes }
        XCTAssertEqual(firstMinutes, 120)
        XCTAssertEqual(secondMinutes, 480)
        XCTAssertEqual(firstMinutes + secondMinutes, 600)
    }

    func testMomentsIncludePreNotice() {
        let start = date(2026, 11, 27, 12, 0)
        let moments = planner().moments(from: start, days: 2, preNoticeMinutes: 10)
        XCTAssertFalse(moments.isEmpty)
        XCTAssertEqual(moments, moments.sorted { $0.fireDate < $1.fireDate })

        let firstHandoff = moments.first { !$0.isPreNotice }
        XCTAssertEqual(firstHandoff?.fireDate, date(2026, 11, 27, 21, 0))
        XCTAssertEqual(firstHandoff?.incoming, .first)

        let preNotice = moments.first { $0.isPreNotice }
        XCTAssertEqual(preNotice?.fireDate, date(2026, 11, 27, 20, 50))
        XCTAssertEqual(preNotice?.incoming, .first)

        let nightHandoff = moments.first { $0.fireDate == date(2026, 11, 28, 2, 0) }
        XCTAssertEqual(nightHandoff?.outgoing, .first)
        XCTAssertEqual(nightHandoff?.incoming, .second)
    }

    func testMomentsWithoutPreNotice() {
        let moments = planner().moments(from: date(2026, 11, 27, 12, 0), days: 1)
        XCTAssertTrue(moments.allSatisfy { !$0.isPreNotice })
    }

    func testSnapshotNeverTrapsOnBrokenSchedule() {
        let broken = ShiftSchedule(segments: [])
        let planner = ShiftPlanner(schedule: broken, calendar: calendar)
        let snapshot = planner.snapshot(at: date(2026, 11, 28, 1, 0))
        XCTAssertGreaterThan(snapshot.remainingSeconds, 0)
        XCTAssertGreaterThan(snapshot.totalSeconds, 0)
    }
}
