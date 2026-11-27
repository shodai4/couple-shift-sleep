import SwiftUI
import YoruBatonCore

/// いちばんよく開く画面。いまの当番と、次の交代まで。
struct TonightView: View {
    @EnvironmentObject private var model: AppModel
    @State private var showSwapConfirm = false
    @State private var showSOSConfirm = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                header

                TimelineView(.periodic(from: .now, by: 1)) { context in
                    dutyCard(at: context.date)
                }

                actionRow

                if let alert = model.openSOSFromPartner {
                    sosBanner(alert)
                }

                sleepStrip

                recentMemo
            }
            .padding(.horizontal, 18)
            .padding(.top, 12)
            .padding(.bottom, 28)
        }
        .background(Theme.night)
        .scrollIndicators(.hidden)
        .confirmationDialog(swapTitle, isPresented: $showSwapConfirm, titleVisibility: .visible) {
            Button("\(model.settings.names.name(model.partnerSide))に渡す") {
                model.swapDutyNow()
            }
            Button("やめる", role: .cancel) {}
        } message: {
            Text(swapMessage)
        }
        .alert("限界を伝えますか", isPresented: $showSOSConfirm) {
            Button("伝える") { model.sendSOS() }
            Button("やめる", role: .cancel) {}
        } message: {
            Text(model.isPaired
                 ? "つないでいる端末に、交代の合図を送ります。"
                 : "ペアリングしていないため、この端末に記録します。")
        }
    }

    // MARK: 見出し

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(TimeText.dayLabel(Date()))
                .font(Theme.heading(14, weight: .regular))
                .foregroundStyle(Theme.inkSoft)
            Spacer(minLength: 8)
            HStack(spacing: 5) {
                Circle()
                    .fill(model.isPaired ? Theme.moon : Theme.inkFaint)
                    .frame(width: 5, height: 5)
                Text(model.syncLabel)
                    .font(Theme.label(10.5))
                    .foregroundStyle(Theme.inkFaint)
                    .lineLimit(1)
            }
        }
    }

    // MARK: 当番

    private func dutyCard(at date: Date) -> some View {
        let snapshot = model.snapshot(at: date)
        let names = model.settings.names

        return Card(padding: 18) {
            VStack(alignment: .leading, spacing: 13) {
                HStack {
                    Text(snapshot.isShared ? "いま" : "いまの当番")
                        .font(Theme.label(11, weight: .medium))
                        .foregroundStyle(Theme.inkFaint)
                        .tracking(0.5)
                    Spacer(minLength: 4)
                    if snapshot.isOverridden {
                        Text("交代あり")
                            .font(Theme.label(10.5))
                            .foregroundStyle(Theme.warm)
                    }
                }

                Text(names.dutyLabel(snapshot.owner))
                    .font(.system(size: 27, weight: .regular))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)

                HStack(alignment: .firstTextBaseline, spacing: 5) {
                    Text("あと")
                        .font(Theme.label(13))
                        .foregroundStyle(Theme.inkSoft)
                    Text(TimeText.countdown(snapshot.remainingSeconds))
                        .font(Theme.number(snapshot.isShared ? 30 : 34, weight: .light))
                        .foregroundStyle(snapshot.isShared ? Theme.inkSoft : Theme.ink)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                    Spacer(minLength: 0)
                }

                ThinBar(
                    value: snapshot.progress,
                    tint: snapshot.isShared ? Theme.inkFaint : Theme.moon,
                    height: 3
                )

                Text(handoffLine(snapshot))
                    .font(Theme.label(12))
                    .foregroundStyle(Theme.inkSoft)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)

                if snapshot.isOverridden {
                    QuietButton(title: "交代を戻す", tint: Theme.warm) {
                        model.clearTodayOverrides()
                    }
                }
            }
        }
    }

    private func handoffLine(_ snapshot: DutySnapshot) -> String {
        let clock = TimeText.clock(snapshot.currentEnd)
        let names = model.settings.names
        guard let next = snapshot.nextOwner else {
            return "\(clock) に交代"
        }
        if snapshot.isShared {
            return "\(clock) から\(names.name(next))の番"
        }
        if next == .both {
            return "\(clock) で当番おわり"
        }
        return "\(clock) に交代　次は\(names.name(next))"
    }

    private var swapTitle: String {
        "\(model.settings.names.name(model.partnerSide))に渡しますか"
    }

    private var swapMessage: String {
        let snapshot = model.snapshot(at: Date())
        return "この時間帯の残り（\(TimeText.clock(snapshot.currentEnd))まで）を渡します。シフトの設定は変わりません。"
    }

    // MARK: 操作

    private var actionRow: some View {
        let snapshot = model.snapshot(at: Date())
        return Group {
            if snapshot.isShared {
                ActionButton(title: "限界。代わって", tint: Theme.alert, background: Theme.surface) {
                    showSOSConfirm = true
                }
            } else {
                HStack(spacing: 10) {
                    ActionButton(title: "いま交代") {
                        showSwapConfirm = true
                    }
                    ActionButton(title: "限界。代わって", tint: Theme.alert, background: Theme.surface) {
                        showSOSConfirm = true
                    }
                }
            }
        }
    }

    // MARK: 就寝の様子

    private var sleepStrip: some View {
        HStack(spacing: 8) {
            sleepPill(.first)
            sleepPill(.second)
        }
    }

    private func sleepPill(_ owner: ShiftOwner) -> some View {
        let active = model.activeSleep(for: owner)
        let name = model.settings.names.name(owner)
        let text = active.map { "\(name) \(TimeText.minutesLabel($0.minutes(asOf: Date()))) 就寝中" } ?? "\(name) 起きている"

        return HStack(spacing: 6) {
            Circle()
                .fill(active == nil ? Theme.inkFaint.opacity(0.45) : Theme.warm)
                .frame(width: 5, height: 5)
            Text(text)
                .font(Theme.label(11))
                .foregroundStyle(active == nil ? Theme.inkFaint : Theme.inkSoft)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 11)
        .padding(.vertical, 9)
        .background(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(Theme.surface.opacity(0.55))
        )
    }

    // MARK: 合図

    private func sosBanner(_ alert: SOSAlert) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("\(model.settings.names.name(alert.owner))から合図")
                .font(Theme.label(12.5, weight: .medium))
                .foregroundStyle(Theme.alert)
            Text("「\(alert.message)」")
                .font(Theme.label(12))
                .foregroundStyle(Theme.inkSoft)
            HStack(spacing: 14) {
                QuietButton(title: "引き受けた", tint: Theme.ink) {
                    model.acknowledgeSOS(id: alert.id)
                }
                Spacer(minLength: 0)
                Text(TimeText.ago(alert.createdAt, now: Date()))
                    .font(Theme.label(10.5))
                    .foregroundStyle(Theme.inkFaint)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Theme.surface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(Theme.alert.opacity(0.32), lineWidth: 1)
        )
    }

    // MARK: メモ

    private var recentMemo: some View {
        VStack(alignment: .leading, spacing: 9) {
            SectionMark(text: "さいきんの引き継ぎ")

            if model.recentMemos.isEmpty {
                Text("まだありません")
                    .font(Theme.label(12))
                    .foregroundStyle(Theme.inkFaint)
                    .padding(.top, 2)
            } else {
                ForEach(model.recentMemos.prefix(3)) { memo in
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(model.settings.names.shortLabel(memo.author))
                            .font(Theme.label(10))
                            .foregroundStyle(Theme.inkFaint)
                            .frame(width: 34, alignment: .leading)
                        Text(memo.text)
                            .font(Theme.label(12.5))
                            .foregroundStyle(Theme.inkSoft)
                            .lineLimit(1)
                        Spacer(minLength: 6)
                        Text(TimeText.stamp(memo.createdAt, now: Date()))
                            .font(Theme.label(10.5))
                            .foregroundStyle(Theme.inkFaint)
                    }
                }
            }
        }
    }
}
