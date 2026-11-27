import SwiftUI
import YoruBatonCore

/// ふたりの当番と睡眠の収支、そして記録。
struct RecordView: View {
    @EnvironmentObject private var model: AppModel
    @State private var days = 7

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                periodPicker
                balanceCard
                sleepSection
                freeDaySection
                historySection
            }
            .padding(.horizontal, 18)
            .padding(.top, 14)
            .padding(.bottom, 28)
        }
        .background(Theme.night)
        .scrollIndicators(.hidden)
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

        return Card(padding: 16) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    Text("当番の割合")
                        .font(Theme.label(11, weight: .medium))
                        .foregroundStyle(Theme.inkFaint)
                        .tracking(0.5)
                    Spacer(minLength: 4)
                    Text("\(names.name(.first)) \(percent(summary.dutyShare(of: .first)))　\(names.name(.second)) \(percent(summary.dutyShare(of: .second)))")
                        .font(Theme.label(11))
                        .foregroundStyle(Theme.inkSoft)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }

                SplitBar(firstShare: summary.dutyShare(of: .first))

                Hairline()

                parentRow(summary.first)
                parentRow(summary.second)

                Hairline()

                HStack(spacing: 8) {
                    Text("ふたりで見た時間 \(TimeText.minutesLabel(summary.sharedMinutes))")
                    Spacer(minLength: 4)
                    Text("\(days)日間")
                }
                .font(Theme.label(10.5))
                .foregroundStyle(Theme.inkFaint)
                .lineLimit(1)

                if let note = summary.gapNote(names: names) {
                    Text(note)
                        .font(Theme.label(11.5))
                        .foregroundStyle(Theme.warm)
                        .lineLimit(1)
                }
            }
        }
    }

    private func percent(_ share: Double) -> String {
        "\(Int((share * 100).rounded()))%"
    }

    private func parentRow(_ balance: ParentBalance) -> some View {
        // 1日8時間を満点として、睡眠の棒にする。
        let target = Double(days * 480)
        let value = min(1, Double(balance.sleepMinutes) / max(1, target))

        return VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(model.settings.names.name(balance.owner))
                    .font(Theme.heading(13.5))
                    .foregroundStyle(Theme.ink)
                Spacer(minLength: 4)
                Text("当番 \(TimeText.minutesLabel(balance.dutyMinutes))")
                    .font(Theme.number(12.5, weight: .medium))
                    .foregroundStyle(Theme.inkSoft)
                    .lineLimit(1)
            }

            ThinBar(value: value, tint: Theme.warm, height: 3)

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
            SectionMark(text: "睡眠")
            ForEach([ShiftOwner.first, .second], id: \.self) { owner in
                sleepRow(owner)
            }
        }
    }

    private func sleepRow(_ owner: ShiftOwner) -> some View {
        let active = model.activeSleep(for: owner)
        let name = model.settings.names.name(owner)

        return HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(name)
                    .font(Theme.heading(13))
                    .foregroundStyle(Theme.ink)
                Text(active.map { "就寝中 \(TimeText.minutesLabel($0.minutes(asOf: Date())))" } ?? "起きている")
                    .font(Theme.label(10.5))
                    .foregroundStyle(active == nil ? Theme.inkFaint : Theme.warm)
            }
            Spacer(minLength: 4)
            Button {
                model.toggleSleep(for: owner)
            } label: {
                Text(active == nil ? "寝る" : "起きた")
                    .font(Theme.label(12.5, weight: .medium))
                    .foregroundStyle(Theme.ink)
                    .frame(width: 84, height: 36)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(Theme.surfaceHigh)
                    )
            }
            .buttonStyle(.plain)
        }
        .padding(.vertical, 4)
    }

    // MARK: フリーDAY

    private var freeDaySection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionMark(text: "フリーDAY")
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

    private func freeChip(_ owner: ShiftOwner) -> some View {
        let taken = model.hasFreeDayToday(for: owner)
        return Chip(
            title: "\(model.settings.names.name(owner)) \(taken ? "今日とった" : "今日とる")",
            isSelected: taken
        ) {
            model.toggleFreeDay(for: owner)
        }
    }

    // MARK: 履歴

    private var historySection: some View {
        VStack(alignment: .leading, spacing: 9) {
            SectionMark(text: "記録した睡眠")

            let items = Array(
                model.records.sleeps
                    .filter { !$0.isDeleted }
                    .sorted { $0.start > $1.start }
                    .prefix(10)
            )

            if items.isEmpty {
                Text("まだありません")
                    .font(Theme.label(12))
                    .foregroundStyle(Theme.inkFaint)
            } else {
                ForEach(items) { record in
                    sleepHistoryRow(record)
                }
            }
        }
    }

    private func sleepHistoryRow(_ record: SleepRecord) -> some View {
        let now = Date()
        let finish = record.end.map { TimeText.clock($0) } ?? "就寝中"

        return HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(model.settings.names.shortLabel(record.owner))
                .font(Theme.label(10))
                .foregroundStyle(Theme.inkFaint)
                .frame(width: 32, alignment: .leading)
            Text("\(TimeText.stamp(record.start, now: now))〜\(finish)")
                .font(Theme.label(11.5))
                .foregroundStyle(Theme.inkSoft)
                .lineLimit(1)
            Spacer(minLength: 4)
            Text(TimeText.minutesLabel(record.minutes(asOf: now)))
                .font(Theme.number(11.5))
                .foregroundStyle(Theme.inkFaint)
        }
        .contextMenu {
            Button(role: .destructive) {
                model.deleteSleep(id: record.id)
            } label: {
                Text("削除")
            }
        }
    }
}
