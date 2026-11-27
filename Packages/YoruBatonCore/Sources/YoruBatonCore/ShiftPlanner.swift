import Foundation

// MARK: - 手動の交代

/// 「いま交代する」で入れた、今夜かぎりの交代。
///
/// スケジュールそのものは変えず、この期間だけ当番を入れ替える。
/// 期間が終われば元のスケジュールに戻る。
public struct DutyOverride: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    /// 交代した時刻（この時刻から）。
    public var from: Date
    /// 元の時間帯が終わる時刻（この時刻まで）。
    public var to: Date
    /// 交代して入る人。
    public var owner: ShiftOwner
    public var createdAt: Date

    public init(
        id: UUID = UUID(),
        from: Date,
        to: Date,
        owner: ShiftOwner,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.from = from
        self.to = to
        self.owner = owner
        self.createdAt = createdAt
    }

    public func isActive(at date: Date) -> Bool {
        from <= date && date < to
    }
}

// MARK: - 時間帯の実体

/// 実際の日時の幅を持った当番の時間帯。
public struct ShiftOccurrence: Hashable, Sendable {
    public let start: Date
    public let end: Date
    public let owner: ShiftOwner

    public init(start: Date, end: Date, owner: ShiftOwner) {
        self.start = start
        self.end = end
        self.owner = owner
    }

    public var duration: TimeInterval { end.timeIntervalSince(start) }
    public var durationMinutes: Int { Int((duration / 60).rounded()) }
    public var isShared: Bool { owner == .both }

    public func contains(_ date: Date) -> Bool {
        start <= date && date < end
    }

    /// 期間で切り取ったものを返す。重なりがなければ nil。
    public func clipped(to window: DateInterval) -> ShiftOccurrence? {
        let lower = max(start, window.start)
        let upper = min(end, window.end)
        guard upper > lower else { return nil }
        return ShiftOccurrence(start: lower, end: upper, owner: owner)
    }
}

// MARK: - いまの当番

/// ある瞬間の当番の様子。画面とウィジェットはこれだけを見ればよい。
public struct DutySnapshot: Hashable, Sendable {
    public let now: Date
    public let owner: ShiftOwner
    public let currentStart: Date
    public let currentEnd: Date
    public let nextOwner: ShiftOwner?
    public let nextStart: Date?
    /// 手動の交代が効いているか。
    public let isOverridden: Bool

    public init(
        now: Date,
        owner: ShiftOwner,
        currentStart: Date,
        currentEnd: Date,
        nextOwner: ShiftOwner?,
        nextStart: Date?,
        isOverridden: Bool
    ) {
        self.now = now
        self.owner = owner
        self.currentStart = currentStart
        self.currentEnd = currentEnd
        self.nextOwner = nextOwner
        self.nextStart = nextStart
        self.isOverridden = isOverridden
    }

    /// 次の交代までの残り（秒）。0 より小さくならない。
    public var remainingSeconds: Int {
        max(0, Int(currentEnd.timeIntervalSince(now).rounded()))
    }

    /// この時間帯の長さ（秒）。0 で割らない。
    public var totalSeconds: Int {
        max(60, Int(currentEnd.timeIntervalSince(currentStart).rounded()))
    }

    /// 時間帯の進み具合（0...1）。
    public var progress: Double {
        let value = 1.0 - Double(remainingSeconds) / Double(totalSeconds)
        return min(max(value, 0), 1)
    }

    public var isShared: Bool { owner == .both }
}

// MARK: - 予定を解く

/// スケジュールと手動の交代から、実際の当番を解く。
public struct ShiftPlanner {
    public var schedule: ShiftSchedule
    public var calendar: Calendar

    public init(schedule: ShiftSchedule = .standard, calendar: Calendar = .current) {
        self.schedule = schedule.normalized()
        self.calendar = calendar
    }

    // MARK: 時間帯を並べる

    /// スケジュールどおりの時間帯を、指定の期間にかかる分だけ並べる。
    public func baseOccurrences(from start: Date, to end: Date) -> [ShiftOccurrence] {
        guard end > start else { return [] }
        var result: [ShiftOccurrence] = []
        let firstDay = calendar.startOfDay(for: start)
        guard var day = calendar.date(byAdding: .day, value: -1, to: firstDay) else { return [] }
        let guardLimit = end.addingTimeInterval(60 * 60 * 24 * 2)

        while day < end, day < guardLimit {
            for segment in schedule.segments {
                let segmentStart = day.addingTimeInterval(TimeInterval(segment.startMinute * 60))
                let segmentEnd = segmentStart.addingTimeInterval(TimeInterval(segment.durationMinutes * 60))
                if segmentEnd > start, segmentStart < end {
                    result.append(ShiftOccurrence(start: segmentStart, end: segmentEnd, owner: segment.owner))
                }
            }
            guard let nextDay = calendar.date(byAdding: .day, value: 1, to: day) else { break }
            day = nextDay
        }
        return result.sorted { $0.start < $1.start }
    }

    /// 手動の交代を反映した時間帯。重なりは切り分ける。
    public func occurrences(
        from start: Date,
        to end: Date,
        overrides: [DutyOverride] = []
    ) -> [ShiftOccurrence] {
        let base = baseOccurrences(from: start, to: end)
        let active = overrides
            .filter { $0.to > $0.from }
            .sorted { $0.from < $1.from }
        guard !active.isEmpty else { return base }

        var result: [ShiftOccurrence] = []
        for occurrence in base {
            result.append(contentsOf: split(occurrence, with: active))
        }
        return result.sorted { $0.start < $1.start }
    }

    private func split(_ occurrence: ShiftOccurrence, with overrides: [DutyOverride]) -> [ShiftOccurrence] {
        let relevant = overrides.filter { $0.from < occurrence.end && $0.to > occurrence.start }
        guard !relevant.isEmpty else { return [occurrence] }

        var pieces: [ShiftOccurrence] = []
        var cursor = occurrence.start
        var owner = occurrence.owner
        for override in relevant {
            let begin = max(override.from, cursor)
            let finish = min(override.to, occurrence.end)
            guard finish > begin else { continue }
            if begin > cursor {
                pieces.append(ShiftOccurrence(start: cursor, end: begin, owner: owner))
            }
            pieces.append(ShiftOccurrence(start: begin, end: finish, owner: override.owner))
            cursor = finish
            owner = override.owner
        }
        if cursor < occurrence.end {
            pieces.append(ShiftOccurrence(start: cursor, end: occurrence.end, owner: owner))
        }
        return pieces
    }

    // MARK: いまの当番

    public func snapshot(at now: Date, overrides: [DutyOverride] = []) -> DutySnapshot {
        let windowStart = now.addingTimeInterval(-60 * 60 * 26)
        let windowEnd = now.addingTimeInterval(60 * 60 * 50)
        let list = occurrences(from: windowStart, to: windowEnd, overrides: overrides)

        guard let index = list.lastIndex(where: { $0.contains(now) }) else {
            // スケジュールが壊れていても落とさない。
            let fallbackOwner = schedule.segments.first?.owner ?? .both
            return DutySnapshot(
                now: now,
                owner: fallbackOwner,
                currentStart: now,
                currentEnd: now.addingTimeInterval(60 * 30),
                nextOwner: nil,
                nextStart: nil,
                isOverridden: false
            )
        }

        let current = list[index]
        var nextOwner: ShiftOwner?
        var nextStart: Date?
        var cursor = index + 1
        while cursor < list.count {
            if list[cursor].owner != current.owner {
                nextOwner = list[cursor].owner
                nextStart = list[cursor].start
                break
            }
            cursor += 1
        }

        let overridden = overrides.contains { $0.isActive(at: now) }
        return DutySnapshot(
            now: now,
            owner: current.owner,
            currentStart: current.start,
            currentEnd: current.end,
            nextOwner: nextOwner,
            nextStart: nextStart,
            isOverridden: overridden
        )
    }

    // MARK: 交代の時刻

    /// これからの交代の時刻。通知の予定を立てるのに使う。
    public func moments(from start: Date, days: Int = 7, preNoticeMinutes: Int? = nil) -> [HandoffMoment] {
        let span = TimeInterval(max(1, min(days, 30)) * 86400)
        let list = occurrences(from: start, to: start.addingTimeInterval(span))
        guard list.count > 1 else { return [] }

        var result: [HandoffMoment] = []
        for index in 1..<list.count {
            let previous = list[index - 1]
            let incoming = list[index]
            guard incoming.start > start else { continue }
            result.append(
                HandoffMoment(
                    fireDate: incoming.start,
                    outgoing: previous.owner,
                    incoming: incoming.owner,
                    isPreNotice: false
                )
            )
            if let offset = preNoticeMinutes, offset > 0 {
                let fireDate = incoming.start.addingTimeInterval(TimeInterval(-offset * 60))
                if fireDate > start {
                    result.append(
                        HandoffMoment(
                            fireDate: fireDate,
                            outgoing: previous.owner,
                            incoming: incoming.owner,
                            isPreNotice: true
                        )
                    )
                }
            }
        }
        return result.sorted { $0.fireDate < $1.fireDate }
    }
}

// MARK: - 交代の時刻

public struct HandoffMoment: Hashable, Sendable {
    public let fireDate: Date
    public let outgoing: ShiftOwner
    public let incoming: ShiftOwner
    /// 事前のお知らせか。
    public let isPreNotice: Bool

    public init(fireDate: Date, outgoing: ShiftOwner, incoming: ShiftOwner, isPreNotice: Bool) {
        self.fireDate = fireDate
        self.outgoing = outgoing
        self.incoming = incoming
        self.isPreNotice = isPreNotice
    }
}
