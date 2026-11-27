import Foundation

// MARK: - 睡眠

/// 親の睡眠。寝た時刻だけ入れて、起きたら終わりを入れる。
/// 終わりが空のままなら「いま寝ている」とみなす。
public struct SleepRecord: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var owner: ShiftOwner
    public var start: Date
    public var end: Date?
    public var updatedAt: Date
    public var isDeleted: Bool

    public init(
        id: UUID = UUID(),
        owner: ShiftOwner,
        start: Date,
        end: Date? = nil,
        updatedAt: Date = Date(),
        isDeleted: Bool = false
    ) {
        self.id = id
        self.owner = owner
        self.start = start
        self.end = end
        self.updatedAt = updatedAt
        self.isDeleted = isDeleted
    }

    public var isActive: Bool { end == nil && !isDeleted }

    /// 実際の幅。終わりが空なら「いま」まで。終わりが開始より前なら0分。
    public func interval(asOf now: Date) -> DateInterval {
        let finish = max(end ?? now, start)
        return DateInterval(start: start, end: finish)
    }

    public func minutes(asOf now: Date) -> Int {
        let seconds = interval(asOf: now).duration
        return max(0, Int((seconds / 60).rounded()))
    }
}

// MARK: - フリーDAY

/// 息抜きの日。1日単位で残す。
public struct FreeDayRecord: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var owner: ShiftOwner
    /// その日の0時。
    public var day: Date
    public var note: String
    public var updatedAt: Date
    public var isDeleted: Bool

    public init(
        id: UUID = UUID(),
        owner: ShiftOwner,
        day: Date,
        note: String = "",
        updatedAt: Date = Date(),
        isDeleted: Bool = false
    ) {
        self.id = id
        self.owner = owner
        self.day = day
        self.note = note
        self.updatedAt = updatedAt
        self.isDeleted = isDeleted
    }
}

// MARK: - 引き継ぎメモ

/// メモの種類。入力の手間を減らす見出しだけを持つ。
public enum MemoTemplate: String, Codable, CaseIterable, Hashable, Sendable {
    case milk
    case diaper
    case medicine
    case mood
    case temperature
    case other

    public var label: String {
        switch self {
        case .milk: return "ミルク"
        case .diaper: return "おむつ"
        case .medicine: return "薬"
        case .mood: return "機嫌"
        case .temperature: return "体温"
        case .other: return "その他"
        }
    }

    /// 入力欄に入れておく書き出し。
    public var prefix: String {
        switch self {
        case .milk: return "ミルク "
        case .diaper: return "おむつ "
        case .medicine: return "薬 "
        case .mood: return "機嫌 "
        case .temperature: return "体温 "
        case .other: return ""
        }
    }
}

/// 交代のときに渡す短いメモ。
public struct HandoffMemo: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var author: ShiftOwner
    public var template: MemoTemplate
    public var text: String
    public var createdAt: Date
    public var updatedAt: Date
    public var isDeleted: Bool

    public init(
        id: UUID = UUID(),
        author: ShiftOwner,
        template: MemoTemplate = .other,
        text: String,
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        isDeleted: Bool = false
    ) {
        self.id = id
        self.author = author
        self.template = template
        self.text = HandoffMemo.cleaned(text)
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.isDeleted = isDeleted
    }

    /// 長すぎるメモは保存しない（1行で読める長さに）。
    public static func cleaned(_ raw: String) -> String {
        String(raw.trimmingCharacters(in: .whitespacesAndNewlines).prefix(80))
    }
}

// MARK: - 緊急の交代

/// 「限界なので代わってほしい」の合図。
public struct SOSAlert: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var owner: ShiftOwner
    public var message: String
    public var createdAt: Date
    public var acknowledgedAt: Date?

    public init(
        id: UUID = UUID(),
        owner: ShiftOwner,
        message: String = "限界なので代わってほしい",
        createdAt: Date = Date(),
        acknowledgedAt: Date? = nil
    ) {
        self.id = id
        self.owner = owner
        self.message = message
        self.createdAt = createdAt
        self.acknowledgedAt = acknowledgedAt
    }

    public var isOpen: Bool { acknowledgedAt == nil }
}

// MARK: - 記録のまとまり

/// 端末に残す記録一式。同期の単位でもある。
public struct RecordBook: Codable, Hashable, Sendable {
    public var sleeps: [SleepRecord]
    public var freeDays: [FreeDayRecord]
    public var memos: [HandoffMemo]
    public var sos: [SOSAlert]
    public var overrides: [DutyOverride]

    public init(
        sleeps: [SleepRecord] = [],
        freeDays: [FreeDayRecord] = [],
        memos: [HandoffMemo] = [],
        sos: [SOSAlert] = [],
        overrides: [DutyOverride] = []
    ) {
        self.sleeps = sleeps
        self.freeDays = freeDays
        self.memos = memos
        self.sos = sos
        self.overrides = overrides
    }

    /// いま続いている睡眠（あれば）。
    public func activeSleep(for owner: ShiftOwner, now: Date) -> SleepRecord? {
        sleeps
            .filter { !$0.isDeleted && $0.owner == owner && $0.end == nil && $0.start <= now }
            .max { $0.start < $1.start }
    }

    /// 直近のメモから指定件数。
    public func recentMemos(limit: Int = 3) -> [HandoffMemo] {
        memos
            .filter { !$0.isDeleted }
            .sorted { $0.createdAt > $1.createdAt }
            .prefix(limit)
            .map { $0 }
    }

    /// 開いたままのSOS。
    public var openSOS: [SOSAlert] {
        sos.filter { $0.isOpen }.sorted { $0.createdAt > $1.createdAt }
    }

    /// 終わった交代を片付ける。古い手動交代は残さない。
    public func pruningOverrides(before date: Date) -> RecordBook {
        var copy = self
        copy.overrides = overrides.filter { $0.to > date.addingTimeInterval(-60 * 60 * 24 * 3) }
        return copy
    }
}
