import Foundation

// MARK: - 記録の共通の顔

/// 同期で突き合わせる記録。新しいほうを採り、削除も「消した」という記録として残す。
public protocol SyncRecord: Identifiable where ID == UUID {
    var updatedAt: Date { get }
    var isDeleted: Bool { get }
}

extension SleepRecord: SyncRecord {}
extension FreeDayRecord: SyncRecord {}
extension HandoffMemo: SyncRecord {}

// MARK: - 同期するひとかたまり

/// 1台分の状態。CloudKit にはこの形を暗号化して置く。
public struct SyncEnvelope: Codable, Hashable, Sendable {
    public var version: Int
    public var deviceID: String
    public var updatedAt: Date
    public var namesUpdatedAt: Date
    public var scheduleUpdatedAt: Date
    public var names: ParentNames
    public var schedule: ShiftSchedule
    public var records: RecordBook

    public init(
        version: Int = 1,
        deviceID: String,
        updatedAt: Date = Date(),
        namesUpdatedAt: Date? = nil,
        scheduleUpdatedAt: Date? = nil,
        names: ParentNames = .standard,
        schedule: ShiftSchedule = .standard,
        records: RecordBook = RecordBook()
    ) {
        self.version = version
        self.deviceID = deviceID
        self.updatedAt = updatedAt
        self.namesUpdatedAt = namesUpdatedAt ?? updatedAt
        self.scheduleUpdatedAt = scheduleUpdatedAt ?? updatedAt
        self.names = names
        self.schedule = schedule
        self.records = records
    }

    /// 以前の形にも耐えるように、欠けている項目は既定で埋める。
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        version = try container.decodeIfPresent(Int.self, forKey: .version) ?? 1
        deviceID = try container.decode(String.self, forKey: .deviceID)
        updatedAt = try container.decode(Date.self, forKey: .updatedAt)
        namesUpdatedAt = try container.decodeIfPresent(Date.self, forKey: .namesUpdatedAt) ?? updatedAt
        scheduleUpdatedAt = try container.decodeIfPresent(Date.self, forKey: .scheduleUpdatedAt) ?? updatedAt
        names = try container.decodeIfPresent(ParentNames.self, forKey: .names) ?? .standard
        schedule = try container.decodeIfPresent(ShiftSchedule.self, forKey: .schedule) ?? .standard
        records = try container.decodeIfPresent(RecordBook.self, forKey: .records) ?? RecordBook()
    }

    private enum CodingKeys: String, CodingKey {
        case version
        case deviceID
        case updatedAt
        case namesUpdatedAt
        case scheduleUpdatedAt
        case names
        case schedule
        case records
    }

    /// 古い記録を落として、通信と保存を軽くする。
    public func pruned(now: Date, keepingDays: Int = 60, limit: Int = 400) -> SyncEnvelope {
        var copy = self
        let oldest = now.addingTimeInterval(-Double(max(keepingDays, 7)) * 86400)

        copy.records.sleeps = SyncEnvelope.trim(records.sleeps, oldest: oldest, limit: limit)
        copy.records.freeDays = SyncEnvelope.trim(records.freeDays, oldest: oldest, limit: limit)
        copy.records.memos = SyncEnvelope.trim(records.memos, oldest: oldest, limit: limit)
        copy.records.overrides = records.overrides
            .filter { $0.to > now.addingTimeInterval(-86400 * 3) }
            .sorted { $0.from < $1.from }
        copy.records.sos = Array(records.sos.sorted { $0.createdAt > $1.createdAt }.prefix(50))
        return copy
    }

    private static func trim<T: SyncRecord>(_ items: [T], oldest: Date, limit: Int) -> [T] {
        items
            .filter { $0.updatedAt > oldest || !$0.isDeleted }
            .sorted { $0.updatedAt > $1.updatedAt }
            .prefix(limit)
            .map { $0 }
    }
}

// MARK: - 突き合わせ

/// 2台の記録を1つにまとめる。同じ記録は新しいほうを採る。
public enum SyncMerger {
    public static func merge(_ local: SyncEnvelope, _ remote: SyncEnvelope) -> SyncEnvelope {
        var result = remote.updatedAt > local.updatedAt ? remote : local

        // 呼び名とシフトは、それぞれ最後に触ったほうの端末を採る。
        result.names = local.namesUpdatedAt >= remote.namesUpdatedAt ? local.names : remote.names
        result.namesUpdatedAt = max(local.namesUpdatedAt, remote.namesUpdatedAt)
        result.schedule = local.scheduleUpdatedAt >= remote.scheduleUpdatedAt ? local.schedule : remote.schedule
        result.scheduleUpdatedAt = max(local.scheduleUpdatedAt, remote.scheduleUpdatedAt)

        result.records.sleeps = mergeRecords(local.records.sleeps, remote.records.sleeps)
        result.records.freeDays = mergeRecords(local.records.freeDays, remote.records.freeDays)
        result.records.memos = mergeRecords(local.records.memos, remote.records.memos)
        result.records.overrides = mergeOverrides(local.records.overrides, remote.records.overrides)
        result.records.sos = mergeAlerts(local.records.sos, remote.records.sos)

        result.version = max(local.version, remote.version)
        result.updatedAt = max(local.updatedAt, remote.updatedAt)
        return result
    }

    public static func mergeRecords<T: SyncRecord>(_ local: [T], _ remote: [T]) -> [T] {
        var byID: [UUID: T] = [:]
        for item in local {
            byID[item.id] = item
        }
        for item in remote {
            if let existing = byID[item.id] {
                if item.updatedAt > existing.updatedAt {
                    byID[item.id] = item
                }
            } else {
                byID[item.id] = item
            }
        }
        return byID.values.sorted { $0.updatedAt > $1.updatedAt }
    }

    public static func mergeOverrides(_ local: [DutyOverride], _ remote: [DutyOverride]) -> [DutyOverride] {
        var byID: [UUID: DutyOverride] = [:]
        for item in local {
            byID[item.id] = item
        }
        for item in remote {
            byID[item.id] = item
        }
        return byID.values.sorted { $0.from < $1.from }
    }

    public static func mergeAlerts(_ local: [SOSAlert], _ remote: [SOSAlert]) -> [SOSAlert] {
        var byID: [UUID: SOSAlert] = [:]
        for item in local {
            byID[item.id] = item
        }
        for item in remote {
            if let existing = byID[item.id] {
                var merged = existing.createdAt <= item.createdAt ? item : existing
                merged.acknowledgedAt = latest(existing.acknowledgedAt, item.acknowledgedAt)
                byID[item.id] = merged
            } else {
                byID[item.id] = item
            }
        }
        return byID.values.sorted { $0.createdAt > $1.createdAt }
    }

    private static func latest(_ a: Date?, _ b: Date?) -> Date? {
        switch (a, b) {
        case let (left?, right?): return max(left, right)
        case let (left?, nil): return left
        case let (nil, right?): return right
        case (nil, nil): return nil
        }
    }
}

// MARK: - JSON

public enum YoruBatonJSON {
    public static func encoder() -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .secondsSince1970
        encoder.outputFormatting = [.sortedKeys]
        return encoder
    }

    public static func decoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        return decoder
    }
}

/// 同期する中身の符号化。暗号化はアプリ側（CryptoKit）で行う。
public enum SyncCoder {
    public static func encode(_ envelope: SyncEnvelope) throws -> Data {
        try YoruBatonJSON.encoder().encode(envelope)
    }

    public static func decode(_ data: Data) throws -> SyncEnvelope {
        try YoruBatonJSON.decoder().decode(SyncEnvelope.self, from: data)
    }
}
