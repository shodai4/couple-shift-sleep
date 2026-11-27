import XCTest
@testable import YoruBatonCore

final class ShiftScheduleTests: XCTestCase {
    func testStandardScheduleCoversWholeDay() {
        let schedule = ShiftSchedule.standard
        XCTAssertEqual(schedule.segments.count, 3)
        XCTAssertEqual(schedule.coverageMinutes, 1440)
        XCTAssertTrue(schedule.isComplete)
    }

    func testStandardOwnersAtKeyTimes() {
        let schedule = ShiftSchedule.standard
        XCTAssertEqual(schedule.owner(atMinute: 21 * 60), .first)
        XCTAssertEqual(schedule.owner(atMinute: 23 * 60 + 59), .first)
        XCTAssertEqual(schedule.owner(atMinute: 0), .first)
        XCTAssertEqual(schedule.owner(atMinute: 1 * 60 + 59), .first)
        XCTAssertEqual(schedule.owner(atMinute: 2 * 60), .second)
        XCTAssertEqual(schedule.owner(atMinute: 6 * 60 + 59), .second)
        XCTAssertEqual(schedule.owner(atMinute: 7 * 60), .both)
        XCTAssertEqual(schedule.owner(atMinute: 20 * 60 + 59), .both)
    }

    func testTwoShiftBuildsExpectedLengths() {
        let schedule = ShiftSchedule.twoShift(startMinute: 21 * 60, handoffMinute: 2 * 60, endMinute: 7 * 60)
        XCTAssertEqual(schedule.segments.count, 3)
        XCTAssertEqual(schedule.coverageMinutes, 1440)

        let first = schedule.segments.first { $0.owner == .first }
        let second = schedule.segments.first { $0.owner == .second }
        let shared = schedule.segments.first { $0.owner == .both }
        XCTAssertEqual(first?.startMinute, 21 * 60)
        XCTAssertEqual(first?.durationMinutes, 5 * 60)
        XCTAssertEqual(second?.startMinute, 2 * 60)
        XCTAssertEqual(second?.durationMinutes, 5 * 60)
        XCTAssertEqual(shared?.startMinute, 7 * 60)
        XCTAssertEqual(shared?.durationMinutes, 14 * 60)
    }

    func testTwoShiftWithUnevenHalves() {
        let schedule = ShiftSchedule.twoShift(startMinute: 22 * 60, handoffMinute: 3 * 60, endMinute: 6 * 60)
        let first = schedule.segments.first { $0.owner == .first }
        let second = schedule.segments.first { $0.owner == .second }
        XCTAssertEqual(first?.durationMinutes, 5 * 60)
        XCTAssertEqual(second?.durationMinutes, 3 * 60)
        XCTAssertEqual(schedule.coverageMinutes, 1440)
    }

    func testTwoShiftFallsBackWhenTimesCollide() {
        let schedule = ShiftSchedule.twoShift(startMinute: 21 * 60, handoffMinute: 21 * 60, endMinute: 7 * 60)
        XCTAssertEqual(schedule.segments, ShiftSchedule.standard.segments)
    }

    func testNormalizeFillsGapWithSharedTime() {
        let schedule = ShiftSchedule(segments: [
            ShiftSegment(startMinute: 21 * 60, durationMinutes: 5 * 60, owner: .first),
        ])
        XCTAssertEqual(schedule.segments.count, 2)
        XCTAssertEqual(schedule.coverageMinutes, 1440)
        let shared = schedule.segments.first { $0.owner == .both }
        XCTAssertEqual(shared?.startMinute, 2 * 60)
        XCTAssertEqual(shared?.durationMinutes, 19 * 60)
    }

    func testNormalizeTrimsOverlap() {
        let schedule = ShiftSchedule(segments: [
            ShiftSegment(startMinute: 21 * 60, durationMinutes: 8 * 60, owner: .first),
            ShiftSegment(startMinute: 2 * 60, durationMinutes: 5 * 60, owner: .second),
        ])
        XCTAssertEqual(schedule.coverageMinutes, 1440)
        let first = schedule.segments.first { $0.owner == .first }
        XCTAssertEqual(first?.durationMinutes, 5 * 60)
    }

    func testNormalizeMergesSameOwnerAcrossMidnight() {
        let schedule = ShiftSchedule(segments: [
            ShiftSegment(startMinute: 0, durationMinutes: 60, owner: .both),
            ShiftSegment(startMinute: 60, durationMinutes: 60, owner: .first),
            ShiftSegment(startMinute: 120, durationMinutes: 1200, owner: .both),
            ShiftSegment(startMinute: 1320, durationMinutes: 120, owner: .both),
        ])
        XCTAssertEqual(schedule.coverageMinutes, 1440)
        XCTAssertEqual(schedule.segments.first { $0.owner == .first }?.durationMinutes, 60)
    }

    func testPresetsAreComplete() {
        for preset in ShiftPreset.all {
            XCTAssertEqual(preset.schedule.coverageMinutes, 1440, preset.title)
            XCTAssertEqual(preset.schedule.segments.filter { $0.owner == .both }.count, 1, preset.title)
        }
    }

    func testSegmentContainsWrappingRange() {
        let segment = ShiftSegment(startMinute: 21 * 60, durationMinutes: 5 * 60, owner: .first)
        XCTAssertTrue(segment.contains(minuteOfDay: 21 * 60))
        XCTAssertTrue(segment.contains(minuteOfDay: 0))
        XCTAssertTrue(segment.contains(minuteOfDay: 1 * 60 + 59))
        XCTAssertFalse(segment.contains(minuteOfDay: 2 * 60))
        XCTAssertFalse(segment.contains(minuteOfDay: 12 * 60))
    }
}
