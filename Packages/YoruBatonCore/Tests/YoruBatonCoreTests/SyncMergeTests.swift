import XCTest
@testable import YoruBatonCore

final class SyncMergeTests: XCTestCase {
    private func envelope(
        device: String,
        updatedAt: Date,
        names: ParentNames = .standard,
        schedule: ShiftSchedule = .standard,
        records: RecordBook = RecordBook()
    ) -> SyncEnvelope {
        SyncEnvelope(
            deviceID: device,
            updatedAt: updatedAt,
            names: names,
            schedule: schedule,
            records: records
        )
    }

    func testNewerSideWinsForSchedule() {
        let old = envelope(
            device: "A",
            updatedAt: date(2026, 11, 27, 10, 0),
            schedule: .standard
        )
        let new = envelope(
            device: "B",
            updatedAt: date(2026, 11, 27, 11, 0),
            names: ParentNames(first: "とうさん", second: "かあさん"),
            schedule: ShiftSchedule.twoShift(startMinute: 22 * 60, handoffMinute: 2 * 60, endMinute: 6 * 60)
        )
        let merged = SyncMerger.merge(old, new)
        XCTAssertEqual(merged.names.first, "とうさん")
        XCTAssertEqual(merged.schedule.segments.first { $0.owner == .first }?.startMinute, 22 * 60)

        let reversed = SyncMerger.merge(new, old)
        XCTAssertEqual(reversed.names.first, "とうさん")
    }

    func testNamesAndScheduleKeepTheirOwnTimestamps() {
        // 記録を足しただけで、相手のシフト変更を上書きしない。
        let local = SyncEnvelope(
            deviceID: "A",
            updatedAt: date(2026, 11, 27, 12, 0),
            namesUpdatedAt: date(2026, 11, 27, 12, 0),
            scheduleUpdatedAt: date(2026, 11, 27, 8, 0),
            names: ParentNames(first: "Aさん"),
            schedule: .standard
        )
        let remote = SyncEnvelope(
            deviceID: "B",
            updatedAt: date(2026, 11, 27, 10, 0),
            namesUpdatedAt: date(2026, 11, 27, 9, 0),
            scheduleUpdatedAt: date(2026, 11, 27, 10, 0),
            names: ParentNames(first: "Bさん"),
            schedule: ShiftSchedule.twoShift(startMinute: 22 * 60, handoffMinute: 2 * 60, endMinute: 6 * 60)
        )
        let merged = SyncMerger.merge(local, remote)
        XCTAssertEqual(merged.names.first, "Aさん")
        XCTAssertEqual(merged.schedule.segments.first { $0.owner == .first }?.startMinute, 22 * 60)
    }

    func testOlderEnvelopeWinsWhenItIsNewer() {
        let local = envelope(device: "A", updatedAt: date(2026, 11, 27, 12, 0), names: ParentNames(first: "A"))
        let remote = envelope(device: "B", updatedAt: date(2026, 11, 27, 9, 0), names: ParentNames(first: "B"))
        let merged = SyncMerger.merge(local, remote)
        XCTAssertEqual(merged.names.first, "A")
    }

    func testRecordsUnionAndNewestWins() {
        let sleepID = UUID()
        let local = envelope(
            device: "A",
            updatedAt: date(2026, 11, 27, 10, 0),
            records: RecordBook(sleeps: [
                SleepRecord(
                    id: sleepID,
                    owner: .first,
                    start: date(2026, 11, 26, 22, 0),
                    end: date(2026, 11, 27, 1, 0),
                    updatedAt: date(2026, 11, 27, 8, 0)
                ),
            ])
        )
        let remote = envelope(
            device: "B",
            updatedAt: date(2026, 11, 27, 11, 0),
            records: RecordBook(sleeps: [
                SleepRecord(
                    id: sleepID,
                    owner: .first,
                    start: date(2026, 11, 26, 22, 0),
                    end: date(2026, 11, 27, 3, 0),
                    updatedAt: date(2026, 11, 27, 10, 0)
                ),
                SleepRecord(
                    owner: .second,
                    start: date(2026, 11, 27, 3, 0),
                    end: date(2026, 11, 27, 6, 0),
                    updatedAt: date(2026, 11, 27, 9, 0)
                ),
            ])
        )
        let merged = SyncMerger.merge(local, remote)
        XCTAssertEqual(merged.records.sleeps.count, 2)
        XCTAssertEqual(merged.records.sleeps.first { $0.id == sleepID }?.minutes(asOf: date(2026, 11, 27, 12, 0)), 300)
    }

    func testDeletionTravelsAsTombstone() {
        let memo = HandoffMemo(
            author: .first,
            text: "ミルク 140",
            createdAt: date(2026, 11, 27, 8, 0),
            updatedAt: date(2026, 11, 27, 8, 0)
        )
        var deleted = memo
        deleted.isDeleted = true
        deleted.updatedAt = date(2026, 11, 27, 11, 0)

        let local = envelope(device: "A", updatedAt: date(2026, 11, 27, 8, 0), records: RecordBook(memos: [memo]))
        let remote = envelope(device: "B", updatedAt: date(2026, 11, 27, 11, 0), records: RecordBook(memos: [deleted]))
        let merged = SyncMerger.merge(local, remote)
        XCTAssertEqual(merged.records.memos.count, 1)
        XCTAssertTrue(merged.records.memos[0].isDeleted)
        XCTAssertTrue(merged.records.recentMemos().isEmpty)
    }

    func testOverrideAndAlertMerge() {
        let override = DutyOverride(
            from: date(2026, 11, 27, 23, 0),
            to: date(2026, 11, 28, 2, 0),
            owner: .second,
            createdAt: date(2026, 11, 27, 23, 0)
        )
        let alert = SOSAlert(owner: .first, createdAt: date(2026, 11, 27, 23, 5))
        var acknowledged = alert
        acknowledged.acknowledgedAt = date(2026, 11, 27, 23, 8)

        let local = envelope(
            device: "A",
            updatedAt: date(2026, 11, 27, 23, 6),
            records: RecordBook(sos: [alert])
        )
        let remote = envelope(
            device: "B",
            updatedAt: date(2026, 11, 27, 23, 9),
            records: RecordBook(sos: [acknowledged], overrides: [override])
        )
        let merged = SyncMerger.merge(local, remote)
        XCTAssertEqual(merged.records.overrides.count, 1)
        XCTAssertEqual(merged.records.sos.count, 1)
        XCTAssertNotNil(merged.records.sos.first?.acknowledgedAt)
        XCTAssertTrue(merged.records.openSOS.isEmpty)
    }

    func testPrunedDropsOldTombstonesButKeepsLiveRecords() {
        let oldTombstone = SleepRecord(
            owner: .first,
            start: date(2026, 8, 1, 22, 0),
            end: date(2026, 8, 2, 1, 0),
            updatedAt: date(2026, 8, 2, 1, 0),
            isDeleted: true
        )
        let oldLive = SleepRecord(
            owner: .first,
            start: date(2026, 8, 3, 22, 0),
            end: date(2026, 8, 4, 1, 0),
            updatedAt: date(2026, 8, 4, 1, 0)
        )
        let envelope = self.envelope(
            device: "A",
            updatedAt: date(2026, 11, 27, 12, 0),
            records: RecordBook(sleeps: [oldTombstone, oldLive])
        )
        let pruned = envelope.pruned(now: date(2026, 11, 27, 12, 0))
        XCTAssertEqual(pruned.records.sleeps.count, 1)
        XCTAssertEqual(pruned.records.sleeps.first?.id, oldLive.id)
    }

    func testJSONRoundTrip() throws {
        let original = envelope(
            device: "A",
            updatedAt: date(2026, 11, 27, 12, 0),
            names: ParentNames(first: "パパ", second: "ママ"),
            records: RecordBook(
                sleeps: [SleepRecord(owner: .first, start: date(2026, 11, 27, 0, 0), end: date(2026, 11, 27, 3, 0))],
                freeDays: [FreeDayRecord(owner: .second, day: date(2026, 11, 26), note: "昼寝")],
                memos: [HandoffMemo(author: .second, template: .milk, text: "ミルク 120")],
                sos: [SOSAlert(owner: .first)],
                overrides: [
                    DutyOverride(
                        from: date(2026, 11, 27, 23, 0),
                        to: date(2026, 11, 28, 2, 0),
                        owner: .second
                    ),
                ]
            )
        )
        let data = try SyncCoder.encode(original)
        let restored = try SyncCoder.decode(data)
        XCTAssertEqual(restored.deviceID, original.deviceID)
        XCTAssertEqual(restored.records.sleeps.count, 1)
        XCTAssertEqual(restored.records.memos.first?.template, .milk)
        XCTAssertEqual(restored.names, original.names)
        XCTAssertEqual(abs(restored.updatedAt.timeIntervalSince1970 - original.updatedAt.timeIntervalSince1970), 0, accuracy: 0.001)
    }

    func testWidgetSnapshotRoundTrip() {
        let snapshot = WidgetSnapshot(
            names: ParentNames(first: "父", second: "母"),
            schedule: .standard,
            overrides: [
                DutyOverride(
                    from: date(2026, 11, 27, 23, 0),
                    to: date(2026, 11, 28, 2, 0),
                    owner: .second
                ),
            ],
            proUnlocked: true,
            paired: true,
            updatedAt: date(2026, 11, 27, 23, 0)
        )
        let data = try? YoruBatonJSON.encoder().encode(snapshot)
        XCTAssertNotNil(data)
        let restored = try? YoruBatonJSON.decoder().decode(WidgetSnapshot.self, from: data ?? Data())
        XCTAssertEqual(restored?.names.first, "父")
        XCTAssertEqual(restored?.overrides.count, 1)
        XCTAssertEqual(restored?.proUnlocked, true)
        XCTAssertEqual(restored?.snapshot(at: date(2026, 11, 27, 23, 30)).owner, .second)
    }
}
