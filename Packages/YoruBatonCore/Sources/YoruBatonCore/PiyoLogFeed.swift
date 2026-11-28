import Foundation

// MARK: - 記録の種類

/// 外部の育児記録データフィード（ぴよログ形式）の種類。
///
/// 知らない種類が来ても落ちないように、`unknown` に寄せる。
public enum PiyoLogEventType: String, Codable, CaseIterable, Hashable, Sendable {
    case formula = "Formula"
    case breastFeeding = "BreastFeeding"
    case expressedBreastMilk = "ExpressedBreastMilk"
    case sleep = "Sleep"
    case wakeUp = "WakeUp"
    case pee = "Pee"
    case poop = "Poop"
    case temperature = "Temperature"
    case memo = "Memo"
    case unknown = "Unknown"

    /// 画面に出す名前。
    public var title: String {
        switch self {
        case .formula: return "ミルク"
        case .breastFeeding: return "母乳"
        case .expressedBreastMilk: return "搾母乳"
        case .sleep: return "ねんね"
        case .wakeUp: return "おめざめ"
        case .pee: return "おしっこ"
        case .poop: return "うんち"
        case .temperature: return "体温"
        case .memo: return "メモ"
        case .unknown: return "記録"
        }
    }

    /// おむつ替えにあたる種類か。
    public var isDiaper: Bool {
        self == .pee || self == .poop
    }

    /// ミルク（哺乳瓶）にあたる種類か。
    public var isMilk: Bool {
        self == .formula || self == .expressedBreastMilk
    }

    /// 睡眠の状態を変える種類か。
    public var isSleepBoundary: Bool {
        self == .sleep || self == .wakeUp
    }
}

// MARK: - 数値

/// 「90 ml」「36.8 celsius」のような値。
public struct PiyoLogValue: Codable, Hashable, Sendable {
    public var value: Double
    public var unit: String

    public init(value: Double, unit: String) {
        self.value = value
        self.unit = unit
    }

    /// 「90ml」「36.8℃」。
    public var text: String {
        let number = PiyoLogValue.numberText(value)
        switch unit.lowercased() {
        case "ml":
            return "\(number)ml"
        case "celsius", "°c":
            return "\(number)℃"
        case "g":
            return "\(number)g"
        case "":
            return number
        default:
            return "\(number)\(unit)"
        }
    }

    /// 小数点以下が0なら整数で見せる。
    public static func numberText(_ value: Double) -> String {
        let rounded = (value * 10).rounded() / 10
        if rounded == rounded.rounded() {
            return String(Int(rounded))
        }
        return String(format: "%.1f", rounded)
    }
}

// MARK: - うんちの様子

/// うんちの量・かたさ・色。どれも省略されることがある。
public struct PiyoLogPoopDetails: Codable, Hashable, Sendable {
    public var amount: String?
    public var hardness: String?
    public var color: String?

    public init(amount: String? = nil, hardness: String? = nil, color: String? = nil) {
        self.amount = amount
        self.hardness = hardness
        self.color = color
    }

    public var text: String {
        [amount, hardness, color]
            .compactMap { item -> String? in
                guard let item, !item.isEmpty else { return nil }
                return item
            }
            .joined(separator: "・")
    }
}

// MARK: - 記録1件

/// データフィードの1件。
public struct PiyoLogRecord: Codable, Hashable, Identifiable, Sendable {
    public var eventID: String
    public var datetime: Date
    public var type: PiyoLogEventType
    /// 受け取ったままの種類の文字列。知らない種類でも表示できるように残す。
    public var rawType: String
    public var value: PiyoLogValue?
    public var memo: String?
    public var last: Bool?
    public var leftTime: Int?
    public var rightTime: Int?
    public var details: PiyoLogPoopDetails?

    public var id: String { eventID }

    public init(
        eventID: String,
        datetime: Date,
        type: PiyoLogEventType,
        rawType: String? = nil,
        value: PiyoLogValue? = nil,
        memo: String? = nil,
        last: Bool? = nil,
        leftTime: Int? = nil,
        rightTime: Int? = nil,
        details: PiyoLogPoopDetails? = nil
    ) {
        self.eventID = eventID
        self.datetime = datetime
        self.type = type
        self.rawType = rawType ?? type.rawValue
        self.value = value
        self.memo = memo
        self.last = last
        self.leftTime = leftTime
        self.rightTime = rightTime
        self.details = details
    }

    /// 一覧に出す1行。「ミルク 90ml」「母乳 左5分 / 右5分」。
    public var summaryText: String {
        switch type {
        case .formula, .expressedBreastMilk:
            guard let value else { return type.title }
            return "\(type.title) \(value.text)"
        case .breastFeeding:
            var pieces: [String] = []
            if let leftTime { pieces.append("左\(leftTime)分") }
            if let rightTime { pieces.append("右\(rightTime)分") }
            guard !pieces.isEmpty else { return type.title }
            return "\(type.title) \(pieces.joined(separator: " / "))"
        case .poop:
            guard let details, !details.text.isEmpty else { return type.title }
            return "\(type.title) \(details.text)"
        case .temperature:
            guard let value else { return type.title }
            return "\(type.title) \(value.text)"
        case .memo:
            guard let memo, !memo.isEmpty else { return type.title }
            return memo
        case .unknown:
            return rawType.isEmpty ? type.title : rawType
        case .sleep, .wakeUp, .pee:
            return type.title
        }
    }

    /// 「最後」など、母乳の付けたし。
    public var breastFeedingSuffix: String? {
        guard type == .breastFeeding, last == true else { return nil }
        return "最後"
    }

    private enum CodingKeys: String, CodingKey {
        case eventID = "event_id"
        case datetime
        case type
        case value
        case memo
        case last
        case leftTime
        case rightTime
        case details
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        eventID = try container.decode(String.self, forKey: .eventID)
        datetime = try container.decode(Date.self, forKey: .datetime)
        let raw = try container.decode(String.self, forKey: .type)
        rawType = raw
        type = PiyoLogEventType(rawValue: raw) ?? .unknown
        value = try container.decodeIfPresent(PiyoLogValue.self, forKey: .value)
        memo = try container.decodeIfPresent(String.self, forKey: .memo)
        last = try container.decodeIfPresent(Bool.self, forKey: .last)
        leftTime = try container.decodeIfPresent(Int.self, forKey: .leftTime)
        rightTime = try container.decodeIfPresent(Int.self, forKey: .rightTime)
        details = try container.decodeIfPresent(PiyoLogPoopDetails.self, forKey: .details)
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(eventID, forKey: .eventID)
        try container.encode(datetime, forKey: .datetime)
        try container.encode(rawType, forKey: .type)
        try container.encodeIfPresent(value, forKey: .value)
        try container.encodeIfPresent(memo, forKey: .memo)
        try container.encodeIfPresent(last, forKey: .last)
        try container.encodeIfPresent(leftTime, forKey: .leftTime)
        try container.encodeIfPresent(rightTime, forKey: .rightTime)
        try container.encodeIfPresent(details, forKey: .details)
    }
}

// MARK: - 期間

/// フィードが持っている期間。
public struct PiyoLogRange: Codable, Hashable, Sendable {
    public var from: Date
    public var to: Date

    public init(from: Date, to: Date) {
        self.from = from
        self.to = to
    }
}

// MARK: - フィード

/// データフィードのひとかたまり。`schema_version: 1` を想定する。
public struct PiyoLogFeed: Codable, Hashable, Sendable {
    public var schemaVersion: Int
    public var generatedAt: Date
    public var range: PiyoLogRange?
    public var records: [PiyoLogRecord]

    public init(
        schemaVersion: Int = 1,
        generatedAt: Date,
        range: PiyoLogRange? = nil,
        records: [PiyoLogRecord]
    ) {
        self.schemaVersion = schemaVersion
        self.generatedAt = generatedAt
        self.range = range
        self.records = records
    }

    /// 古い順に並べ直したもの。
    public var sortedRecords: [PiyoLogRecord] {
        records.sorted { $0.datetime < $1.datetime }
    }

    private enum CodingKeys: String, CodingKey {
        case schemaVersion = "schema_version"
        case generatedAt = "generated_at"
        case range
        case records
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        schemaVersion = try container.decodeIfPresent(Int.self, forKey: .schemaVersion) ?? 1
        range = try container.decodeIfPresent(PiyoLogRange.self, forKey: .range)
        records = try container.decodeIfPresent([PiyoLogRecord].self, forKey: .records) ?? []
        generatedAt = try container.decodeIfPresent(Date.self, forKey: .generatedAt)
            ?? range?.to
            ?? Date(timeIntervalSince1970: 0)
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(schemaVersion, forKey: .schemaVersion)
        try container.encode(generatedAt, forKey: .generatedAt)
        try container.encodeIfPresent(range, forKey: .range)
        try container.encode(records, forKey: .records)
    }

    /// JSON を読む。日時は ISO 8601（UTC、ミリ秒の有無どちらも）。
    public static func decode(_ data: Data) throws -> PiyoLogFeed {
        try PiyoLogCoder.decoder().decode(PiyoLogFeed.self, from: data)
    }

    /// 文字列の JSON を読む。
    public static func parse(_ json: String) throws -> PiyoLogFeed {
        guard let data = json.data(using: .utf8) else {
            throw PiyoLogFeedError.unreadable
        }
        return try decode(data)
    }

    /// 保存やキャッシュのための JSON。
    public func encoded() throws -> Data {
        try PiyoLogCoder.encoder().encode(self)
    }
}

// MARK: - 日時とJSON

/// データフィードの日時の読み書き。UTC の ISO 8601。
public enum PiyoLogDate {
    public static func parse(_ text: String) -> Date? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        let withFraction = ISO8601DateFormatter()
        withFraction.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = withFraction.date(from: trimmed) {
            return date
        }

        let plain = ISO8601DateFormatter()
        plain.formatOptions = [.withInternetDateTime]
        if let date = plain.date(from: trimmed) {
            return date
        }

        let fallback = DateFormatter()
        fallback.locale = Locale(identifier: "en_US_POSIX")
        fallback.timeZone = TimeZone(secondsFromGMT: 0)
        fallback.dateFormat = "yyyy-MM-dd'T'HH:mm:ss"
        return fallback.date(from: trimmed)
    }

    /// 表示用。「11月28日 13:20」
    public static func stamp(_ date: Date, calendar: Calendar = .current) -> String {
        let components = calendar.dateComponents([.month, .day, .hour, .minute], from: date)
        let hour = String(format: "%02d", components.hour ?? 0)
        let minute = String(format: "%02d", components.minute ?? 0)
        return "\(components.month ?? 1)月\(components.day ?? 1)日 \(hour):\(minute)"
    }
}

/// データフィード用の JSON の読み書き。
public enum PiyoLogCoder {
    public static func decoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let text = try container.decode(String.self)
            guard let date = PiyoLogDate.parse(text) else {
                throw DecodingError.dataCorruptedError(
                    in: container,
                    debugDescription: "日時を読めません: \(text)"
                )
            }
            return date
        }
        return decoder
    }

    public static func encoder() -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys]
        return encoder
    }
}

/// データフィードを読めなかったときの種類。
public enum PiyoLogFeedError: LocalizedError, Equatable {
    case unreadable
    case unsupportedSchema(Int)

    public var errorDescription: String? {
        switch self {
        case .unreadable:
            return "データを読めませんでした"
        case .unsupportedSchema(let version):
            return "対応していない形式です（schema_version \(version)）"
        }
    }
}

// MARK: - URL

/// データフィードのURLの点検。パスワードと同じ扱いなので、画面には伏せて出す。
public enum PiyoLogFeedURL {
    public static let host = "feed.piyolog.com"
    public static let pathPrefix = "/v1/feed/"

    /// 正しい形なら、整えた URL を返す。前後の空白や改行は落とす。
    public static func validate(_ raw: String) -> URL? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              let components = URLComponents(string: trimmed),
              components.scheme?.lowercased() == "https",
              let host = components.host?.lowercased(),
              host == PiyoLogFeedURL.host,
              components.user == nil,
              components.password == nil,
              components.port == nil,
              components.query == nil,
              components.fragment == nil
        else {
            return nil
        }

        let path = components.path
        guard path.hasPrefix(PiyoLogFeedURL.pathPrefix) else { return nil }
        let rest = path.dropFirst(PiyoLogFeedURL.pathPrefix.count).split(separator: "/", omittingEmptySubsequences: false)
        guard rest.count >= 2, rest.allSatisfy({ !$0.isEmpty }) else { return nil }
        return components.url
    }

    public static func isAcceptable(_ raw: String) -> Bool {
        validate(raw) != nil
    }

    /// 画面に出す伏せ字。「https://feed.piyolog.com/v1/feed/•••」
    public static func masked(_ raw: String) -> String {
        guard isAcceptable(raw) else { return "未設定" }
        return "https://\(host)\(pathPrefix)•••"
    }
}

// MARK: - 取得の間隔

/// 過剰なアクセスを避けるための間隔。最短60秒。
public enum PiyoLogThrottle {
    public static let minimumInterval: TimeInterval = 60

    public static func canFetch(lastFetchedAt: Date?, now: Date) -> Bool {
        guard let lastFetchedAt else { return true }
        return now.timeIntervalSince(lastFetchedAt) >= PiyoLogThrottle.minimumInterval
    }

    /// 次に取得できるまでの秒数（0 なら今すぐ可）。
    public static func remainingSeconds(lastFetchedAt: Date?, now: Date) -> Int {
        guard let lastFetchedAt else { return 0 }
        let remaining = PiyoLogThrottle.minimumInterval - now.timeIntervalSince(lastFetchedAt)
        return max(0, Int(remaining.rounded(.up)))
    }
}

// MARK: - 直近のまとめ

/// 引き継ぎタブに出す、直近の育児記録のまとめ。
public struct PiyoLogSummary: Hashable, Sendable {
    public var generatedAt: Date
    public var eventCount: Int
    public var latestMilk: PiyoLogRecord?
    public var latestBreastFeeding: PiyoLogRecord?
    public var latestPee: PiyoLogRecord?
    public var latestPoop: PiyoLogRecord?
    public var latestTemperature: PiyoLogRecord?
    public var latestMemo: PiyoLogRecord?
    /// いま寝ているか。
    public var isSleeping: Bool
    /// 寝た時刻（寝ているとき）。
    public var sleepStartedAt: Date?
    /// 最後に起きた時刻。
    public var lastWakeUpAt: Date?
    /// 新しい順の数件。
    public var timeline: [PiyoLogRecord]

    public init(
        generatedAt: Date,
        eventCount: Int,
        latestMilk: PiyoLogRecord? = nil,
        latestBreastFeeding: PiyoLogRecord? = nil,
        latestPee: PiyoLogRecord? = nil,
        latestPoop: PiyoLogRecord? = nil,
        latestTemperature: PiyoLogRecord? = nil,
        latestMemo: PiyoLogRecord? = nil,
        isSleeping: Bool = false,
        sleepStartedAt: Date? = nil,
        lastWakeUpAt: Date? = nil,
        timeline: [PiyoLogRecord] = []
    ) {
        self.generatedAt = generatedAt
        self.eventCount = eventCount
        self.latestMilk = latestMilk
        self.latestBreastFeeding = latestBreastFeeding
        self.latestPee = latestPee
        self.latestPoop = latestPoop
        self.latestTemperature = latestTemperature
        self.latestMemo = latestMemo
        self.isSleeping = isSleeping
        self.sleepStartedAt = sleepStartedAt
        self.lastWakeUpAt = lastWakeUpAt
        self.timeline = timeline
    }

    /// おむつの最新（おしっこ・うんちの新しいほう）。
    public var latestDiaper: PiyoLogRecord? {
        switch (latestPee, latestPoop) {
        case let (pee?, poop?):
            return pee.datetime >= poop.datetime ? pee : poop
        case let (pee?, nil):
            return pee
        case let (nil, poop?):
            return poop
        case (nil, nil):
            return nil
        }
    }

    /// 何も記録がないか。
    public var isEmpty: Bool {
        eventCount == 0
    }

    /// フィードからまとめる。`timelineLimit` は一覧に出す件数。
    public static func make(
        from feed: PiyoLogFeed,
        now: Date = Date(),
        timelineLimit: Int = 5
    ) -> PiyoLogSummary {
        var summary = PiyoLogSummary(generatedAt: feed.generatedAt, eventCount: feed.records.count)
        let ordered = feed.sortedRecords

        for record in ordered {
            switch record.type {
            case .formula, .expressedBreastMilk:
                summary.latestMilk = record
            case .breastFeeding:
                summary.latestBreastFeeding = record
            case .pee:
                summary.latestPee = record
            case .poop:
                summary.latestPoop = record
            case .temperature:
                summary.latestTemperature = record
            case .memo:
                summary.latestMemo = record
            case .sleep:
                summary.isSleeping = true
                summary.sleepStartedAt = record.datetime
            case .wakeUp:
                summary.isSleeping = false
                summary.lastWakeUpAt = record.datetime
            case .unknown:
                break
            }
        }

        // 起きたあとに「ねんね」が来ていないなら、寝た時刻は残さない。
        if !summary.isSleeping {
            summary.sleepStartedAt = nil
        }

        summary.timeline = Array(ordered.reversed().prefix(max(0, timelineLimit)))
        return summary
    }
}
