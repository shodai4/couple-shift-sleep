import Foundation

// MARK: - ひとり分の集計

public struct ParentBalance: Hashable, Sendable {
    public let owner: ShiftOwner
    /// 単独で見た当番の合計（分）。
    public let dutyMinutes: Int
    /// 記録した睡眠の合計（分）。
    public let sleepMinutes: Int
    /// フリーDAYの数。
    public let freeDays: Int
    /// いちばん長く続けて眠れた時間（分）。
    public let longestSleepMinutes: Int

    public init(
        owner: ShiftOwner,
        dutyMinutes: Int,
        sleepMinutes: Int,
        freeDays: Int,
        longestSleepMinutes: Int
    ) {
        self.owner = owner
        self.dutyMinutes = dutyMinutes
        self.sleepMinutes = sleepMinutes
        self.freeDays = freeDays
        self.longestSleepMinutes = longestSleepMinutes
    }

    public var dutyHours: Double { Double(dutyMinutes) / 60 }
    public var sleepHours: Double { Double(sleepMinutes) / 60 }
}

// MARK: - ふたりの比べ

/// 直近の期間の、ふたりの当番・睡眠・フリーDAY。
public struct BalanceSummary: Hashable, Sendable {
    public let window: DateInterval
    public let first: ParentBalance
    public let second: ParentBalance
    /// ふたりで見た時間（分）。当番の比べには入れない。
    public let sharedMinutes: Int

    public init(
        window: DateInterval,
        first: ParentBalance,
        second: ParentBalance,
        sharedMinutes: Int
    ) {
        self.window = window
        self.first = first
        self.second = second
        self.sharedMinutes = sharedMinutes
    }

    public func balance(for owner: ShiftOwner) -> ParentBalance {
        owner == .second ? second : first
    }

    public var dutyMinutes: Int { first.dutyMinutes + second.dutyMinutes }

    /// 当番の割合（0...1）。当番が0のときは 0.5 を返す。
    public func dutyShare(of owner: ShiftOwner) -> Double {
        let total = dutyMinutes
        guard total > 0 else { return 0.5 }
        return Double(balance(for: owner).dutyMinutes) / Double(total)
    }

    /// 当番の差（%ポイント）。先の人から見た差。
    public var dutyGapPoints: Int {
        let total = dutyMinutes
        guard total > 0 else { return 0 }
        let diff = Double(first.dutyMinutes - second.dutyMinutes) / Double(total) * 100
        return Int(diff.rounded())
    }

    public var sleepGapMinutes: Int {
        first.sleepMinutes - second.sleepMinutes
    }

    public var freeDayGap: Int {
        first.freeDays - second.freeDays
    }

    /// 偏りの言い方。差が小さいときは何も言わない。
    public func gapNote(names: ParentNames) -> String? {
        let gap = dutyGapPoints
        if abs(gap) >= 15 {
            let heavier = gap > 0 ? names.name(.first) : names.name(.second)
            return "当番が\(heavier)に寄っています"
        }
        let sleepGap = sleepGapMinutes
        if abs(sleepGap) >= 180 {
            let shorter = sleepGap > 0 ? names.name(.second) : names.name(.first)
            return "\(shorter)の睡眠が短めです"
        }
        return nil
    }
}

// MARK: - 集計

public enum BalanceCalculator {
    /// 直近 days 日の期間。終わりは now。
    public static func window(days: Int, endingAt now: Date, calendar: Calendar = .current) -> DateInterval {
        let startOfDay = calendar.startOfDay(for: now)
        let start = calendar.date(byAdding: .day, value: -max(1, days) + 1, to: startOfDay) ?? now.addingTimeInterval(-86400)
        return DateInterval(start: start, end: now)
    }

    public static func summarize(
        planner: ShiftPlanner,
        records: RecordBook,
        window: DateInterval,
        now: Date
    ) -> BalanceSummary {
        var duty: [ShiftOwner: Int] = [.first: 0, .second: 0]
        var shared = 0

        let occurrences = planner.occurrences(
            from: window.start,
            to: window.end,
            overrides: records.overrides
        )
        for occurrence in occurrences {
            guard let clipped = occurrence.clipped(to: window) else { continue }
            let minutes = max(0, Int((clipped.duration / 60).rounded()))
            if clipped.owner.isSingle {
                duty[clipped.owner, default: 0] += minutes
            } else if clipped.owner == .both {
                shared += minutes
            }
        }

        var sleepMinutes: [ShiftOwner: Int] = [.first: 0, .second: 0]
        var longestSleep: [ShiftOwner: Int] = [.first: 0, .second: 0]
        for record in records.sleeps where !record.isDeleted {
            let interval = record.interval(asOf: now)
            guard let clipped = clip(interval, to: window) else { continue }
            let minutes = max(0, Int((clipped.duration / 60).rounded()))
            guard minutes > 0, record.owner.isSingle else { continue }
            sleepMinutes[record.owner, default: 0] += minutes
            longestSleep[record.owner] = max(longestSleep[record.owner] ?? 0, record.minutes(asOf: now))
        }

        var freeDays: [ShiftOwner: Int] = [.first: 0, .second: 0]
        for record in records.freeDays where !record.isDeleted {
            guard record.day >= window.start, record.day < window.end else { continue }
            guard record.owner.isSingle else { continue }
            freeDays[record.owner, default: 0] += 1
        }

        let first = ParentBalance(
            owner: .first,
            dutyMinutes: duty[.first] ?? 0,
            sleepMinutes: sleepMinutes[.first] ?? 0,
            freeDays: freeDays[.first] ?? 0,
            longestSleepMinutes: longestSleep[.first] ?? 0
        )
        let second = ParentBalance(
            owner: .second,
            dutyMinutes: duty[.second] ?? 0,
            sleepMinutes: sleepMinutes[.second] ?? 0,
            freeDays: freeDays[.second] ?? 0,
            longestSleepMinutes: longestSleep[.second] ?? 0
        )
        return BalanceSummary(window: window, first: first, second: second, sharedMinutes: shared)
    }

    static func clip(_ interval: DateInterval, to window: DateInterval) -> DateInterval? {
        let lower = max(interval.start, window.start)
        let upper = min(interval.end, window.end)
        guard upper > lower else { return nil }
        return DateInterval(start: lower, end: upper)
    }
}
