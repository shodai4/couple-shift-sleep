import SwiftUI
import YoruBatonCore

/// ふたりの当番と睡眠の収支、そして記録。
struct RecordView: View {
    @EnvironmentObject private var model: AppModel
    @State private var days = 7

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                header
                periodPicker
                balanceCard
                sleepSection
                freeDaySection
                historySection
            }
            .padding(.horizontal, 18)
            .padding(.top, 10)
            .padding(.bottom, 16)
        }
        .background(Theme.bg)
        .scrollIndicators(.hidden)
    }

    // MARK: 見出し

    private var header: some View {
        HStack(alignment: .center, spacing: 12) {
            Badge(symbol: "chart.bar.fill", tint: Theme.blue, size: 44)
            VStack(alignment: .leading, spacing: 2) {
                Text("記録")
                    .font(Theme.label(11, weight: .bold))
                    .foregroundStyle(Theme.blue)
                Text("ふたりの収支")
                    .font(Theme.title(20))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
        }
    }

    // MARK: 期間

    private var periodPicker: some View {
        HStack(spacing: 8) {
            Chip(title: "直近7日", isSelected: days == 7) {
                days = 7
            }
            Chip(title: "直近30日", isSelected: days == 30) {
                if model.proUnlocked {
                    days = 30
                } else {
                    model.show("30日の記録は Pro で見られます")
                }
            }
            Spacer(minLength: 4)
            if !model.proUnlocked {
                Text("30日は Pro")
                    .font(Theme.label(10))
                    .foregroundStyle(Theme.inkFaint)
                    .lineLimit(1)
            }
        }
    }

    // MARK: 収支

    private var balanceCard: some View {
        let summary = model.summary(days: days)
        let names = model.settings.names

        return Card(padding: 18, tint: Theme.blue) {
            VStack(alignment: .leading, spacing: 13) {
                HStack(spacing: 8) {
                    Text("当番の割合")
                        .font(Theme.label(11, weight: .bold))
                        .foregroundStyle(Theme.inkFaint)
                    Spacer(minLength: 4)
                    Text("\(days)日間")
                        .font(Theme.label(10))
                        .foregroundStyle(Theme.inkFaint)
                }

                SplitBar(firstShare: summary.dutyShare(of: .first))

                HStack(spacing: 10) {
                    shareLabel(owner: .first, share: summary.dutyShare(of: .first), name: names.name(.first))
                    Spacer(minLength: 0)
                    shareLabel(owner: .second, share: summary.dutyShare(of: .second), name: names.name(.second))
                }

                Hairline()

                parentRow(summary.first)
                parentRow(summary.second)

                Hairline()

                HStack(spacing: 8) {
                    Text("ふたりで見た時間 \(TimeText.minutesLabel(summary.sharedMinutes))")
                    Spacer(minLength: 4)
                }
                .font(Theme.label(10.5))
                .foregroundStyle(Theme.inkFaint)
                .lineLimit(1)

                if let note = summary.gapNote(names: names) {
                    HStack(spacing: 6) {
                        Image(systemName: "sparkles")
                            .font(.system(size: 10, weight: .bold))
                        Text(note)
                            .font(Theme.label(11.5, weight: .semibold))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .foregroundStyle(Theme.butter)
                }
            }
        }
    }

    private func shareLabel(owner: ShiftOwner, share: Double, name: String) -> some View {
        HStack(spacing: 5) {
            Circle()
                .fill(Theme.parent(owner))
                .frame(width: 8, height: 8)
            Text(name)
                .font(Theme.label(10.5, weight: .semibold))
                .foregroundStyle(Theme.inkSoft)
                .lineLimit(1)
            Text("\(Int((share * 100).rounded()))%")
                .font(Theme.number(13, weight: .bold))
                .foregroundStyle(Theme.parent(owner))
        }
    }

    private func parentRow(_ balance: ParentBalance) -> some View {
        // 1日8時間を満点として、睡眠の棒にする。
        let target = Double(days * 480)
        let value = min(1, Double(balance.sleepMinutes) / max(1, target))

        return VStack(alignment: .leading, spacing: 7) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Badge(symbol: "person.fill", tint: Theme.parent(balance.owner), size: 24)
                Text(model.settings.names.name(balance.owner))
                    .font(Theme.heading(13.5))
                    .foregroundStyle(Theme.ink)
                Spacer(minLength: 4)
                Text("当番 \(TimeText.minutesLabel(balance.dutyMinutes))")
                    .font(Theme.number(12, weight: .semibold))
                    .foregroundStyle(Theme.inkSoft)
                    .lineLimit(1)
            }

            ThinBar(value: value, tint: Theme.parent(balance.owner), height: 6)

            HStack(spacing: 10) {
                Text("睡眠 \(TimeText.minutesLabel(balance.sleepMinutes))")
                Text("最長 \(TimeText.minutesLabel(balance.longestSleepMinutes))")
                Text("フリー \(balance.freeDays)日")
                Spacer(minLength: 0)
            }
            .font(Theme.label(10.5))
            .foregroundStyle(Theme.inkFaint)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
        }
        .padding(.vertical, 2)
    }

    // MARK: 睡眠

    private var sleepSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionMark(text: "睡眠", symbol: "bed.double.fill", tint: Theme.sleep)
            Card(padding: 14) {
                VStack(spacing: 0) {
                    sleepRow(.first)
                    Hairline()
                        .padding(.vertical, 2)
                    sleepRow(.second)
                }
            }
        }
    }

    private func sleepRow(_ owner: ShiftOwner) -> some View {
        let active = model.activeSleep(for: owner)
        let name = model.settings.names.name(owner)

        return HStack(spacing: 11) {
            Badge(
                symbol: active == nil ? "sun.max.fill" : "moon.zzz.fill",
                tint: active == nil ? Theme.butter : Theme.sleep,
                size: 34
            )
            VStack(alignment: .leading, spacing: 2) {
                Text(name)
                    .font(Theme.heading(13))
                    .foregroundStyle(Theme.ink)
                Text(active.map { "就寝中 \(TimeText.minutesLabel($0.minutes(asOf: Date())))" } ?? "起きている")
                    .font(Theme.label(10.5))
                    .foregroundStyle(active == nil ? Theme.inkFaint : Theme.sleep)
            }
            Spacer(minLength: 4)
            Button {
                model.toggleSleep(for: owner)
            } label: {
                Text(active == nil ? "寝る" : "起きた")
                    .font(Theme.label(12.5, weight: .bold))
                    .foregroundStyle(active == nil ? Theme.sleep : .white)
                    .frame(width: 84, height: 36)
                    .background(
                        Capsule(style: .continuous)
                            .fill(active == nil ? Theme.sleepSoft : Theme.sleep)
                    )
            }
            .buttonStyle(.plain)
        }
        .padding(.vertical, 7)
    }

    // MARK: フリーDAY

    private var freeDaySection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionMark(text: "フリーDAY", symbol: "leaf.fill", tint: Theme.mint)
            Card(padding: 14) {
                VStack(alignment: .leading, spacing: 9) {
                    Text("息抜きの日です。1日単位で残せます。")
                        .font(Theme.label(10.5))
                        .foregroundStyle(Theme.inkFaint)
                    HStack(spacing: 8) {
                        freeChip(.first)
                        freeChip(.second)
                        Spacer(minLength: 0)
                    }
                }
            }
        }
    }

    private func freeChip(_ owner: ShiftOwner) -> some View {
        let taken = model.hasFreeDayToday(for: owner)
        return Chip(
            title: "\(model.settings.names.name(owner)) \(taken ? "今日とった" : "今日とる")",
            isSelected: taken,
            symbol: taken ? "checkmark.circle.fill" : "leaf"
        ) {
            model.toggleFreeDay(for: owner)
        }
    }

    // MARK: 履歴

    private var historySection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionMark(text: "記録した睡眠", symbol: "list.bullet", tint: Theme.sleep)

            let items = Array(
                model.records.sleeps
                    .filter { !$0.isDeleted }
                    .sorted { $0.start > $1.start }
                    .prefix(10)
            )

            Card(padding: 14) {
                VStack(alignment: .leading, spacing: 9) {
                    if items.isEmpty {
                        Text("まだありません")
                            .font(Theme.label(11.5))
                            .foregroundStyle(Theme.inkFaint)
                    } else {
                        ForEach(items) { record in
                            sleepHistoryRow(record)
                        }
                    }
                }
            }
        }
    }

    private func sleepHistoryRow(_ record: SleepRecord) -> some View {
        let now = Date()
        let finish = record.end.map { TimeText.clock($0) } ?? "就寝中"

        return HStack(alignment: .firstTextBaseline, spacing: 8) {
            Circle()
                .fill(Theme.parent(record.owner))
                .frame(width: 6, height: 6)
            Text(model.settings.names.shortLabel(record.owner))
                .font(Theme.label(10, weight: .semibold))
                .foregroundStyle(Theme.inkSoft)
                .frame(width: 38, alignment: .leading)
            Text("\(TimeText.stamp(record.start, now: now))〜\(finish)")
                .font(Theme.label(11.5))
                .foregroundStyle(Theme.inkSoft)
                .lineLimit(1)
            Spacer(minLength: 4)
            Text(TimeText.minutesLabel(record.minutes(asOf: now)))
                .font(Theme.number(11, weight: .medium))
                .foregroundStyle(Theme.inkFaint)
        }
        .padding(.vertical, 2)
        .contextMenu {
            Button(role: .destructive) {
                model.deleteSleep(id: record.id)
            } label: {
                Label("削除", systemImage: "trash")
            }
        }
    }
}
