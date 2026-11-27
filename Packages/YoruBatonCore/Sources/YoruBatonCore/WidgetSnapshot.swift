import Foundation

// MARK: - ウィジェットに渡す写し

/// アプリが書き、ウィジェットが読む、いまの設定の写し。
///
/// 記録の全部は渡さない。当番と交代時刻を出すのに要るものだけ。
public struct WidgetSnapshot: Codable, Hashable, Sendable {
    public var names: ParentNames
    public var schedule: ShiftSchedule
    public var overrides: [DutyOverride]
    public var proUnlocked: Bool
    public var paired: Bool
    public var updatedAt: Date

    public init(
        names: ParentNames = .standard,
        schedule: ShiftSchedule = .standard,
        overrides: [DutyOverride] = [],
        proUnlocked: Bool = false,
        paired: Bool = false,
        updatedAt: Date = Date()
    ) {
        self.names = names
        self.schedule = schedule
        self.overrides = overrides
        self.proUnlocked = proUnlocked
        self.paired = paired
        self.updatedAt = updatedAt
    }

    /// ウィジェットの見本（設定前・読み込み前）。
    public static let placeholder = WidgetSnapshot(
        names: .standard,
        schedule: .standard,
        overrides: [],
        proUnlocked: true,
        paired: false,
        updatedAt: Date(timeIntervalSince1970: 0)
    )

    public var planner: ShiftPlanner {
        ShiftPlanner(schedule: schedule)
    }

    /// この瞬間の当番。まだこの時間帯が始まっていなければ、次の時間帯を返す。
    public func snapshot(at date: Date) -> DutySnapshot {
        planner.snapshot(at: date, overrides: overrides)
    }
}

// MARK: - アプリとウィジェットの受け渡し

/// App Group の保存場所。アプリとウィジェットが同じ設定を見るために使う。
public enum SharedStorage {
    public static let appGroupIdentifier = "group.com.shodai4.coupleshiftsleep"
    public static let snapshotKey = "widget.snapshot.v1"

    public static func defaults() -> UserDefaults? {
        UserDefaults(suiteName: appGroupIdentifier)
    }

    public static func write(_ snapshot: WidgetSnapshot) {
        guard let data = try? YoruBatonJSON.encoder().encode(snapshot),
              let text = String(data: data, encoding: .utf8) else { return }
        defaults()?.set(text, forKey: snapshotKey)
    }

    public static func read() -> WidgetSnapshot? {
        guard let text = defaults()?.string(forKey: snapshotKey),
              let data = text.data(using: .utf8) else { return nil }
        return try? YoruBatonJSON.decoder().decode(WidgetSnapshot.self, from: data)
    }

    public static func clear() {
        defaults()?.removeObject(forKey: snapshotKey)
    }
}
