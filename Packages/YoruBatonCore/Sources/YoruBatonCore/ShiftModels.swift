import Foundation

// MARK: - 当番の人

/// 夜の2交代なので、ふたりの親と「ふたりで」の3通りだけを持つ。
public enum ShiftOwner: String, Codable, CaseIterable, Hashable, Sendable {
    case first
    case second
    case both

    /// ひとりで見ている時間か。
    public var isSingle: Bool { self != .both }

    /// もう一方の親。ふたりのときは自分を返す。
    public var other: ShiftOwner {
        switch self {
        case .first: return .second
        case .second: return .first
        case .both: return .both
        }
    }
}

// MARK: - 呼び名

/// 親の呼び名。設定で変えられる。空のときは既定に戻す。
public struct ParentNames: Codable, Hashable, Sendable {
    public var first: String
    public var second: String

    public init(first: String = "パパ", second: String = "ママ") {
        self.first = ParentNames.cleaned(first, fallback: "パパ")
        self.second = ParentNames.cleaned(second, fallback: "ママ")
    }

    public static let standard = ParentNames()

    /// 名前だけ。「パパ」
    public func name(_ owner: ShiftOwner) -> String {
        switch owner {
        case .first: return first
        case .second: return second
        case .both: return "ふたり"
        }
    }

    /// 当番の言い方。「パパの番」「ふたりで」
    public func dutyLabel(_ owner: ShiftOwner) -> String {
        owner == .both ? "ふたりで" : "\(name(owner))の番"
    }

    /// 短い言い方。ロック画面のように幅が狭い場所で使う。「パパ番」
    public func shortLabel(_ owner: ShiftOwner) -> String {
        owner == .both ? "ふたり" : "\(name(owner))番"
    }

    /// 前後の空白を落とし、長すぎる名前は8文字で切る。
    public static func cleaned(_ raw: String, fallback: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return fallback }
        return String(trimmed.prefix(8))
    }
}

// MARK: - 時間帯

/// 1日のなかのひとつの時間帯。0時からの分で表す。
///
/// 21:00 から 5時間（= 02:00 まで）のように日をまたぐことができる。
/// `durationMinutes` は 1440 を超えない。
public struct ShiftSegment: Codable, Hashable, Identifiable, Sendable {
    /// 0時からの分。0...1439。
    public var startMinute: Int
    /// 長さ（分）。1...1440。
    public var durationMinutes: Int
    public var owner: ShiftOwner

    /// 開始位置が同じ時間帯はひとつだけなので、開始位置を識別子にする。
    public var id: Int { startMinute }

    /// 1440 を超えることがある（日をまたぐ時間帯）。
    public var endMinute: Int { startMinute + durationMinutes }

    public init(startMinute: Int, durationMinutes: Int, owner: ShiftOwner) {
        self.startMinute = startMinute
        self.durationMinutes = durationMinutes
        self.owner = owner
    }

    /// その時刻（0時からの分）がこの時間帯に入るか。日をまたいでも正しく判定する。
    public func contains(minuteOfDay minute: Int) -> Bool {
        let value = ((minute % 1440) + 1440) % 1440
        if endMinute <= 1440 {
            return value >= startMinute && value < endMinute
        }
        return value >= startMinute || value < endMinute - 1440
    }
}

// MARK: - シフト

/// 1日を隙間なく区切った時間帯の並び。合計は必ず 1440 分になる。
public struct ShiftSchedule: Codable, Hashable, Sendable {
    public var segments: [ShiftSegment]

    public init(segments: [ShiftSegment]) {
        self.segments = ShiftSchedule.normalized(segments)
    }

    /// 21:00〜02:00 をパパ、02:00〜07:00 をママ、残りはふたりで。
    public static let standard = ShiftSchedule(
        segments: [
            ShiftSegment(startMinute: 21 * 60, durationMinutes: 5 * 60, owner: .first),
            ShiftSegment(startMinute: 2 * 60, durationMinutes: 5 * 60, owner: .second),
            ShiftSegment(startMinute: 7 * 60, durationMinutes: 14 * 60, owner: .both),
        ]
    )

    /// 夜の2交代をつくる。開始・交代・終了の3つの時刻から、残りを「ふたりで」で埋める。
    public static func twoShift(startMinute: Int, handoffMinute: Int, endMinute: Int) -> ShiftSchedule {
        let start = ((startMinute % 1440) + 1440) % 1440
        let handoff = ((handoffMinute % 1440) + 1440) % 1440
        let end = ((endMinute % 1440) + 1440) % 1440
        let firstLength = ShiftSchedule.forwardMinutes(from: start, to: handoff)
        let secondLength = ShiftSchedule.forwardMinutes(from: handoff, to: end)
        guard firstLength > 0, secondLength > 0, firstLength + secondLength <= 1440 else {
            return .standard
        }
        let sharedLength = 1440 - firstLength - secondLength
        var segments = [
            ShiftSegment(startMinute: start, durationMinutes: firstLength, owner: .first),
            ShiftSegment(startMinute: handoff, durationMinutes: secondLength, owner: .second),
        ]
        if sharedLength > 0 {
            segments.append(ShiftSegment(startMinute: end, durationMinutes: sharedLength, owner: .both))
        }
        return ShiftSchedule(segments: segments)
    }

    /// 正規化したものを返す（並べ替え・隙間をふたりで埋める・同じ当番をまとめる）。
    public func normalized() -> ShiftSchedule {
        ShiftSchedule(segments: segments)
    }

    public var coverageMinutes: Int {
        segments.reduce(0) { $0 + $1.durationMinutes }
    }

    /// 1日が隙間なく埋まっているか。
    public var isComplete: Bool { coverageMinutes == 1440 }

    /// その時刻の当番。
    public func owner(atMinute minute: Int) -> ShiftOwner {
        let value = ((minute % 1440) + 1440) % 1440
        for segment in segments where segment.contains(minuteOfDay: value) {
            return segment.owner
        }
        return .both
    }

    /// 単独の当番の時間帯だけを取り出す（交代の通知に使う）。
    public var singleOwnerSegments: [ShiftSegment] {
        segments.filter { $0.owner.isSingle }
    }

    // MARK: 正規化

    /// 並べ替え、重なりを切り、隙間を「ふたりで」で埋め、続く同じ当番をまとめる。
    static func normalized(_ input: [ShiftSegment]) -> [ShiftSegment] {
        var items = input
            .filter { $0.durationMinutes > 0 }
            .map {
                ShiftSegment(
                    startMinute: min(max($0.startMinute, 0), 1439),
                    durationMinutes: min($0.durationMinutes, 1440),
                    owner: $0.owner
                )
            }
            .sorted { $0.startMinute < $1.startMinute }

        guard !items.isEmpty else { return defaultSegments }

        // 同じ開始位置は後から来たものを採る。
        var deduped: [ShiftSegment] = []
        for item in items {
            if let last = deduped.last, last.startMinute == item.startMinute {
                deduped[deduped.count - 1] = item
            } else {
                deduped.append(item)
            }
        }
        items = deduped

        // 次の時間帯の開始までに切り詰める。
        var clipped: [ShiftSegment] = []
        for (index, item) in items.enumerated() {
            let limit = index + 1 < items.count
                ? items[index + 1].startMinute
                : items[0].startMinute + 1440
            let duration = min(item.durationMinutes, limit - item.startMinute)
            if duration > 0 {
                clipped.append(
                    ShiftSegment(
                        startMinute: item.startMinute,
                        durationMinutes: duration,
                        owner: item.owner
                    )
                )
            }
        }
        guard let firstItem = clipped.first else { return defaultSegments }

        // 隙間は「ふたりで」で埋める。
        var filled: [ShiftSegment] = []
        var cursor = firstItem.startMinute
        for item in clipped {
            if item.startMinute > cursor {
                filled.append(
                    ShiftSegment(
                        startMinute: cursor % 1440,
                        durationMinutes: item.startMinute - cursor,
                        owner: .both
                    )
                )
            }
            filled.append(item)
            cursor = item.startMinute + item.durationMinutes
        }
        let wrapEnd = firstItem.startMinute + 1440
        if cursor < wrapEnd {
            filled.append(
                ShiftSegment(
                    startMinute: cursor % 1440,
                    durationMinutes: wrapEnd - cursor,
                    owner: .both
                )
            )
        }

        // 続けて同じ当番ならひとつにまとめる。
        var merged: [ShiftSegment] = []
        for item in filled {
            if let last = merged.last, last.owner == item.owner {
                merged[merged.count - 1] = ShiftSegment(
                    startMinute: last.startMinute,
                    durationMinutes: last.durationMinutes + item.durationMinutes,
                    owner: last.owner
                )
            } else {
                merged.append(item)
            }
        }

        // 日をまたいで末尾と先頭が同じ当番なら、先頭に寄せる。
        if merged.count > 1, let last = merged.last, let first = merged.first, last.owner == first.owner {
            merged.removeLast()
            merged[0] = ShiftSegment(
                startMinute: last.startMinute,
                durationMinutes: last.durationMinutes + first.durationMinutes,
                owner: first.owner
            )
            merged.sort { $0.startMinute < $1.startMinute }
        }
        return merged
    }

    /// 何も設定がないときの並び。
    static var defaultSegments: [ShiftSegment] {
        [
            ShiftSegment(startMinute: 2 * 60, durationMinutes: 5 * 60, owner: .second),
            ShiftSegment(startMinute: 7 * 60, durationMinutes: 14 * 60, owner: .both),
            ShiftSegment(startMinute: 21 * 60, durationMinutes: 5 * 60, owner: .first),
        ]
    }

    /// a から b へ時計回りに進んだ分数（0...1439）。
    public static func forwardMinutes(from a: Int, to b: Int) -> Int {
        let start = ((a % 1440) + 1440) % 1440
        let end = ((b % 1440) + 1440) % 1440
        let delta = end - start
        return delta >= 0 ? delta : delta + 1440
    }
}

// MARK: - プリセット

/// 設定画面に並べる、よくある夜の2交代。
public struct ShiftPreset: Identifiable, Hashable, Sendable {
    public let title: String
    public let startMinute: Int
    public let handoffMinute: Int
    public let endMinute: Int

    public var id: String { "\(startMinute)-\(handoffMinute)-\(endMinute)" }

    public init(title: String, startMinute: Int, handoffMinute: Int, endMinute: Int) {
        self.title = title
        self.startMinute = startMinute
        self.handoffMinute = handoffMinute
        self.endMinute = endMinute
    }

    public var schedule: ShiftSchedule {
        ShiftSchedule.twoShift(
            startMinute: startMinute,
            handoffMinute: handoffMinute,
            endMinute: endMinute
        )
    }

    /// 「21:00 から 5時間ずつ」
    public var detail: String {
        let first = ShiftSchedule.forwardMinutes(from: startMinute, to: handoffMinute)
        return "\(TimeText.clock(minuteOfDay: startMinute)) から \(TimeText.minutesLabel(first))ずつ"
    }

    public static let all: [ShiftPreset] = [
        ShiftPreset(title: "21時から5時間", startMinute: 21 * 60, handoffMinute: 2 * 60, endMinute: 7 * 60),
        ShiftPreset(title: "22時から4時間", startMinute: 22 * 60, handoffMinute: 2 * 60, endMinute: 6 * 60),
        ShiftPreset(title: "20時から6時間", startMinute: 20 * 60, handoffMinute: 2 * 60, endMinute: 8 * 60),
        ShiftPreset(title: "23時から4時間", startMinute: 23 * 60, handoffMinute: 3 * 60, endMinute: 7 * 60),
    ]
}
