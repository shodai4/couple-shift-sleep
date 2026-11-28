import XCTest
@testable import YoruBatonCore

final class PiyoLogFeedTests: XCTestCase {
    /// 公式のデータフィード（schema_version: 1）に合わせた見本。日時は UTC。
    private let sampleJSON = """
    {
      "schema_version": 1,
      "generated_at": "2026-11-28T04:07:00Z",
      "range": {"from": "2026-11-21T00:00:00Z", "to": "2026-11-28T04:07:00Z"},
      "records": [
        {"event_id": "e1", "datetime": "2026-11-27T21:40:00Z", "type": "Formula", "value": {"value": 90, "unit": "ml"}},
        {"event_id": "e2", "datetime": "2026-11-27T22:25:00Z", "type": "BreastFeeding", "last": true, "leftTime": 5, "rightTime": 5},
        {"event_id": "e3", "datetime": "2026-11-27T23:00:00Z", "type": "Sleep"},
        {"event_id": "e4", "datetime": "2026-11-28T00:30:00Z", "type": "Poop", "details": {"amount": "普通", "hardness": "軟らかい", "color": "黄色"}},
        {"event_id": "e5", "datetime": "2026-11-28T01:20:00Z", "type": "Pee"},
        {"event_id": "e6", "datetime": "2026-11-28T02:00:00Z", "type": "WakeUp"},
        {"event_id": "e7", "datetime": "2026-11-28T03:50:00Z", "type": "ExpressedBreastMilk", "value": {"value": 40, "unit": "ml"}},
        {"event_id": "e8", "datetime": "2026-11-28T04:00:00Z", "type": "Temperature", "value": {"value": 36.8, "unit": "celsius"}},
        {"event_id": "e9", "datetime": "2026-11-28T04:05:00Z", "type": "Memo", "memo": "よく寝た"},
        {"event_id": "e10", "datetime": "2026-11-28T04:06:00Z", "type": "Bath"}
      ]
    }
    """

    // MARK: - URL

    func testValidateAcceptsOfficialShape() {
        let url = PiyoLogFeedURL.validate("https://feed.piyolog.com/v1/feed/weekly/abcd1234/secret5678")
        XCTAssertEqual(url?.host, "feed.piyolog.com")
        XCTAssertEqual(url?.path, "/v1/feed/weekly/abcd1234/secret5678")
        XCTAssertTrue(PiyoLogFeedURL.isAcceptable("https://feed.piyolog.com/v1/feed/daily/id/secret"))
    }

    func testValidateTrimsWhitespaceAndNewlines() {
        let pasted = "  \n https://feed.piyolog.com/v1/feed/daily/id/secret \n "
        XCTAssertNotNil(PiyoLogFeedURL.validate(pasted))
    }

    func testValidateRejectsWrongShape() {
        XCTAssertNil(PiyoLogFeedURL.validate(""))
        XCTAssertNil(PiyoLogFeedURL.validate("http://feed.piyolog.com/v1/feed/daily/id/secret"))
        XCTAssertNil(PiyoLogFeedURL.validate("https://example.com/v1/feed/daily/id/secret"))
        XCTAssertNil(PiyoLogFeedURL.validate("https://feed.piyolog.com/v1/feed/"))
        XCTAssertNil(PiyoLogFeedURL.validate("https://feed.piyolog.com/v1/feed/daily"))
        XCTAssertNil(PiyoLogFeedURL.validate("https://feed.piyolog.com/other/daily/id/secret"))
        XCTAssertNil(PiyoLogFeedURL.validate("https://feed.piyolog.com/v1/feed/daily//secret"))
        XCTAssertNil(PiyoLogFeedURL.validate("https://feed.piyolog.com/v1/feed/daily/id/secret?x=1"))
        XCTAssertNil(PiyoLogFeedURL.validate("not a url"))
    }

    func testMaskedHidesSecret() {
        let masked = PiyoLogFeedURL.masked("https://feed.piyolog.com/v1/feed/daily/id/secret5678")
        XCTAssertFalse(masked.contains("secret5678"))
        XCTAssertEqual(masked, "https://feed.piyolog.com/v1/feed/•••")
        XCTAssertEqual(PiyoLogFeedURL.masked(""), "未設定")
    }

    // MARK: - 読み取り

    func testParseSampleFeed() throws {
        let feed = try PiyoLogFeed.parse(sampleJSON)
        XCTAssertEqual(feed.schemaVersion, 1)
        XCTAssertEqual(feed.generatedAt, date(2026, 11, 28, 13, 7))
        XCTAssertEqual(feed.records.count, 10)
        XCTAssertEqual(feed.range?.from, date(2026, 11, 21, 9, 0))
        XCTAssertEqual(feed.sortedRecords.first?.eventID, "e1")
        XCTAssertEqual(feed.sortedRecords.last?.eventID, "e10")
    }

    func testParseKeepsDetailFields() throws {
        let feed = try PiyoLogFeed.parse(sampleJSON)
        let breast = try XCTUnwrap(feed.records.first { $0.eventID == "e2" })
        XCTAssertEqual(breast.type, .breastFeeding)
        XCTAssertEqual(breast.last, true)
        XCTAssertEqual(breast.leftTime, 5)
        XCTAssertEqual(breast.rightTime, 5)
        XCTAssertEqual(breast.summaryText, "母乳 左5分 / 右5分")
        XCTAssertEqual(breast.breastFeedingSuffix, "最後")

        let poop = try XCTUnwrap(feed.records.first { $0.eventID == "e4" })
        XCTAssertEqual(poop.type, .poop)
        XCTAssertEqual(poop.details?.amount, "普通")
        XCTAssertEqual(poop.details?.hardness, "軟らかい")
        XCTAssertEqual(poop.summaryText, "うんち 普通・軟らかい・黄色")

        let formula = try XCTUnwrap(feed.records.first { $0.eventID == "e1" })
        XCTAssertEqual(formula.value?.text, "90ml")
        XCTAssertEqual(formula.summaryText, "ミルク 90ml")
    }

    func testUnknownTypeIsKept() throws {
        let json = """
        {"schema_version": 1, "generated_at": "2026-11-28T04:07:00Z", "records": [
          {"event_id": "x1", "datetime": "2026-11-28T04:00:00Z", "type": "Bath", "memo": "お風呂"}
        ]}
        """
        let feed = try PiyoLogFeed.parse(json)
        let record = try XCTUnwrap(feed.records.first)
        XCTAssertEqual(record.type, .unknown)
        XCTAssertEqual(record.rawType, "Bath")
        XCTAssertEqual(record.summaryText, "Bath")
    }

    func testMissingOptionalFieldsDoNotFail() throws {
        let json = """
        {"schema_version": 1, "records": [
          {"event_id": "y1", "datetime": "2026-11-28T04:00:00Z", "type": "Pee"},
          {"event_id": "y2", "datetime": "2026-11-28T04:10:00Z", "type": "Temperature"}
        ]}
        """
        let feed = try PiyoLogFeed.parse(json)
        XCTAssertEqual(feed.records.count, 2)
        XCTAssertEqual(feed.records.last?.summaryText, "体温")
        XCTAssertEqual(feed.generatedAt, Date(timeIntervalSince1970: 0))
    }

    func testDecodeRejectsBrokenJSON() {
        XCTAssertThrowsError(try PiyoLogFeed.parse("{not json"))
    }

    func testDateParsesFractionalSecondsAndOffset() {
        XCTAssertEqual(PiyoLogDate.parse("2026-11-28T04:07:00Z"), date(2026, 11, 28, 13, 7))
        XCTAssertEqual(PiyoLogDate.parse("2026-11-28T04:07:00.250Z"), date(2026, 11, 28, 13, 7).addingTimeInterval(0.25))
        XCTAssertEqual(PiyoLogDate.parse("2026-11-28T13:07:00+09:00"), date(2026, 11, 28, 13, 7))
        XCTAssertNil(PiyoLogDate.parse("きのう"))
    }

    // MARK: - まとめ

    func testSummaryPicksLatestOfEachKind() throws {
        let feed = try PiyoLogFeed.parse(sampleJSON)
        let summary = PiyoLogSummary.make(from: feed, now: date(2026, 11, 28, 13, 10))

        XCTAssertEqual(summary.latestMilk?.eventID, "e7")
        XCTAssertEqual(summary.latestMilk?.summaryText, "搾母乳 40ml")
        XCTAssertEqual(summary.latestBreastFeeding?.eventID, "e2")
        XCTAssertEqual(summary.latestPee?.eventID, "e5")
        XCTAssertEqual(summary.latestPoop?.eventID, "e4")
        XCTAssertEqual(summary.latestDiaper?.eventID, "e5")
        XCTAssertEqual(summary.latestTemperature?.value?.text, "36.8℃")
        XCTAssertEqual(summary.latestMemo?.memo, "よく寝た")
        XCTAssertEqual(summary.eventCount, 10)
    }

    func testSummarySleepStateFollowsLastBoundary() throws {
        let feed = try PiyoLogFeed.parse(sampleJSON)
        let awake = PiyoLogSummary.make(from: feed)
        XCTAssertFalse(awake.isSleeping)
        XCTAssertNil(awake.sleepStartedAt)
        XCTAssertEqual(awake.lastWakeUpAt, date(2026, 11, 28, 11, 0))

        let sleepingJSON = """
        {"schema_version": 1, "generated_at": "2026-11-28T04:07:00Z", "records": [
          {"event_id": "s1", "datetime": "2026-11-27T22:00:00Z", "type": "WakeUp"},
          {"event_id": "s2", "datetime": "2026-11-28T03:00:00Z", "type": "Sleep"}
        ]}
        """
        let sleeping = PiyoLogSummary.make(from: try PiyoLogFeed.parse(sleepingJSON))
        XCTAssertTrue(sleeping.isSleeping)
        XCTAssertEqual(sleeping.sleepStartedAt, date(2026, 11, 28, 12, 0))
    }

    func testSummaryTimelineIsNewestFirstAndLimited() throws {
        let feed = try PiyoLogFeed.parse(sampleJSON)
        let summary = PiyoLogSummary.make(from: feed, timelineLimit: 3)
        XCTAssertEqual(summary.timeline.map(\.eventID), ["e10", "e9", "e8"])
        let all = PiyoLogSummary.make(from: feed, timelineLimit: 100)
        XCTAssertEqual(all.timeline.count, 10)
        XCTAssertEqual(all.timeline.first?.eventID, "e10")
    }

    func testEmptyFeedSummary() {
        let feed = PiyoLogFeed(generatedAt: date(2026, 11, 28, 13, 0), records: [])
        let summary = PiyoLogSummary.make(from: feed)
        XCTAssertTrue(summary.isEmpty)
        XCTAssertNil(summary.latestMilk)
        XCTAssertNil(summary.latestDiaper)
        XCTAssertFalse(summary.isSleeping)
        XCTAssertTrue(summary.timeline.isEmpty)
    }

    // MARK: - 取得の間隔

    func testThrottleKeepsSixtySeconds() {
        let last = date(2026, 11, 28, 13, 0)
        XCTAssertTrue(PiyoLogThrottle.canFetch(lastFetchedAt: nil, now: last))
        XCTAssertFalse(PiyoLogThrottle.canFetch(lastFetchedAt: last, now: last.addingTimeInterval(30)))
        XCTAssertEqual(PiyoLogThrottle.remainingSeconds(lastFetchedAt: last, now: last.addingTimeInterval(30)), 30)
        XCTAssertTrue(PiyoLogThrottle.canFetch(lastFetchedAt: last, now: last.addingTimeInterval(60)))
        XCTAssertEqual(PiyoLogThrottle.remainingSeconds(lastFetchedAt: last, now: last.addingTimeInterval(75)), 0)
    }

    // MARK: - 保存の形

    func testFeedRoundTripsThroughJSON() throws {
        let feed = try PiyoLogFeed.parse(sampleJSON)
        let data = try feed.encoded()
        let restored = try PiyoLogFeed.decode(data)
        XCTAssertEqual(restored.records.count, feed.records.count)
        XCTAssertEqual(restored.records.first { $0.eventID == "e2" }?.leftTime, 5)
        XCTAssertEqual(restored.records.first { $0.eventID == "e10" }?.rawType, "Bath")
    }
}
