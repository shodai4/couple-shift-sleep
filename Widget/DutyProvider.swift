import SwiftUI
import WidgetKit
import YoruBatonCore

// MARK: - 1こま

struct DutyEntry: TimelineEntry {
    let date: Date
    let names: ParentNames
    let owner: ShiftOwner
    /// 交代の時刻。
    let handoff: Date
    let nextOwner: ShiftOwner?
    let isShared: Bool
    let progress: Double
    let paired: Bool
    let proUnlocked: Bool

    static let placeholder = DutyEntry(
        date: Date(),
        names: .standard,
        owner: .first,
        handoff: Date().addingTimeInterval(2 * 3600 + 14 * 60),
        nextOwner: .second,
        isShared: false,
        progress: 0.55,
        paired: true,
        proUnlocked: true
    )
}

// MARK: - 予定を組む

struct DutyProvider: TimelineProvider {
    func placeholder(in context: Context) -> DutyEntry {
        .placeholder
    }

    func getSnapshot(in context: Context, completion: @escaping (DutyEntry) -> Void) {
        completion(makeEntries(now: Date()).first ?? .placeholder)
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<DutyEntry>) -> Void) {
        let now = Date()
        let entries = makeEntries(now: now)
        let next = entries.dropFirst().first?.date ?? now.addingTimeInterval(15 * 60)
        completion(Timeline(entries: entries, policy: .after(next)))
    }

    /// いまの1こまと、これから12時間の交代の時刻に1こまずつ。
    /// 数字は Text(timerInterval:) が自分で進むので、境目だけ置けばよい。
    private func makeEntries(now: Date) -> [DutyEntry] {
        let snapshot = SharedStorage.read() ?? .placeholder
        let planner = snapshot.planner
        let horizon = now.addingTimeInterval(12 * 3600)

        var entries = [entry(at: now, snapshot: snapshot, planner: planner)]
        for occurrence in planner.occurrences(from: now, to: horizon, overrides: snapshot.overrides)
        where occurrence.start > now && occurrence.start < horizon {
            entries.append(entry(at: occurrence.start, snapshot: snapshot, planner: planner))
        }
        return Array(entries.sorted { $0.date < $1.date }.prefix(10))
    }

    private func entry(at date: Date, snapshot: WidgetSnapshot, planner: ShiftPlanner) -> DutyEntry {
        let duty = planner.snapshot(at: date, overrides: snapshot.overrides)
        let handoff = max(duty.currentEnd, date.addingTimeInterval(60))
        return DutyEntry(
            date: date,
            names: snapshot.names,
            owner: duty.owner,
            handoff: handoff,
            nextOwner: duty.nextOwner,
            isShared: duty.isShared,
            progress: duty.progress,
            paired: snapshot.paired,
            proUnlocked: snapshot.proUnlocked
        )
    }
}
