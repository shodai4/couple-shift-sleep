import SwiftUI
import YoruBatonCore

/// いちばんよく開く画面。いまの当番と、次の交代まで。
struct TonightView: View {
    @EnvironmentObject private var model: AppModel
    @State private var showSwapConfirm = false
    @State private var showSOSConfirm = false
    @State private var showShift = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                header

                TimelineView(.periodic(from: .now, by: 1)) { context in
                    dutyCard(at: context.date)
                }

                actionRow

                if let alert = model.openSOSFromPartner {
                    sosBanner(alert)
                }

                sleepSection
                recentMemoSection
            }
            .padding(.horizontal, 18)
            .padding(.top, 10)
            .padding(.bottom, 16)
        }
        .background(Theme.bg)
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
        .sheet(isPresented: $showShift) {
            ShiftEditorView()
                .environmentObject(model)
        }
    }

    // MARK: 見出し

    private var header: some View {
        VStack(spacing: 10) {
            HStack(alignment: .center, spacing: 12) {
                Badge(symbol: "moon.stars.fill", tint: Theme.coral, size: 44)

                VStack(alignment: .leading, spacing: 2) {
                    Text("今夜")
                        .font(Theme.label(11, weight: .bold))
                        .foregroundStyle(Theme.coralDeep)
                    Text(TimeText.dayLabel(Date()))
                        .font(Theme.title(21))
                        .foregroundStyle(Theme.ink)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }

                Spacer(minLength: 0)

                Button {
                    showShift = true
                } label: {
                    Image(systemName: "clock.badge.checkmark")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Theme.coralDeep)
                        .frame(width: 40, height: 40)
                        .background(Circle().fill(Theme.coralSoft))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("シフトを変える")
            }

            HStack(spacing: 6) {
                Circle()
                    .fill(model.isPaired ? Theme.mint : Theme.inkFaint)
                    .frame(width: 6, height: 6)
                Text(model.syncLabel)
                    .font(Theme.label(10.5, weight: .semibold))
                    .foregroundStyle(Theme.inkFaint)
                    .lineLimit(1)
                Spacer(minLength: 0)
                Text("\(model.settings.names.name(model.mySide))の端末")
                    .font(Theme.label(10.5))
                    .foregroundStyle(Theme.inkFaint)
                    .lineLimit(1)
            }
            .padding(.horizontal, 4)
        }
    }

    // MARK: 当番

    private func dutyCard(at date: Date) -> some View {
        let snapshot = model.snapshot(at: date)
        let names = model.settings.names
        let tint = snapshot.isShared ? Theme.mint : Theme.parent(snapshot.owner)

        return Card(padding: 18, corner: 26, tint: tint) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .center, spacing: 10) {
                    Badge(
                        symbol: snapshot.isShared ? "figure.2.and.child.holdinghands" : "moon.zzz.fill",
                        tint: tint,
                        size: 40
                    )

                    VStack(alignment: .leading, spacing: 1) {
                        Text(snapshot.isShared ? "いま" : "いまの当番")
                            .font(Theme.label(11, weight: .bold))
                            .foregroundStyle(Theme.inkFaint)
                        Text(names.dutyLabel(snapshot.owner))
                            .font(Theme.title(24))
                            .foregroundStyle(Theme.ink)
                            .lineLimit(1)
                            .minimumScaleFactor(0.65)
                    }

                    Spacer(minLength: 0)

                    if snapshot.isOverridden {
                        Text("交代あり")
                            .font(Theme.label(10.5, weight: .bold))
                            .foregroundStyle(Theme.butter)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 5)
                            .background(Capsule().fill(Theme.butterSoft))
                    }
                }

                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text("あと")
                            .font(Theme.label(13, weight: .semibold))
                            .foregroundStyle(Theme.inkSoft)
                        Text(TimeText.countdown(snapshot.remainingSeconds))
                            .font(Theme.number(snapshot.isShared ? 32 : 38, weight: .bold))
                            .foregroundStyle(snapshot.isShared ? Theme.inkSoft : tint)
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                        Spacer(minLength: 4)
                        Text(TimeText.clock(snapshot.currentEnd))
                            .font(Theme.number(15, weight: .semibold))
                            .foregroundStyle(Theme.inkSoft)
                    }

                    ThinBar(value: snapshot.progress, tint: tint, height: 8)
                }

                HStack(spacing: 6) {
                    Image(systemName: "arrow.triangle.2.circlepath")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(Theme.inkFaint)
                    Text(handoffLine(snapshot))
                        .font(Theme.label(12, weight: .medium))
                        .foregroundStyle(Theme.inkSoft)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                    Spacer(minLength: 0)
                }

                if snapshot.isOverridden {
                    QuietButton(title: "交代を戻す", symbol: "arrow.uturn.backward", tint: Theme.butter) {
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
                ActionButton(
                    title: "限界。代わって",
                    symbol: "hand.raised.fill",
                    tint: Theme.alert,
                    background: Theme.alertSoft
                ) {
                    showSOSConfirm = true
                }
            } else {
                HStack(spacing: 10) {
                    PrimaryButton(title: "いま交代", symbol: "arrow.left.arrow.right") {
                        showSwapConfirm = true
                    }
                    ActionButton(
                        title: "限界。代わって",
                        symbol: "hand.raised.fill",
                        tint: Theme.alert,
                        background: Theme.alertSoft
                    ) {
                        showSOSConfirm = true
                    }
                }
            }
        }
    }

    // MARK: いまの様子

    private var sleepSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionMark(text: "いまの様子", symbol: "bed.double.fill", tint: Theme.sleep)

            Card(padding: 14) {
                HStack(spacing: 10) {
                    sleepPill(.first)
                    sleepPill(.second)
                }
            }
        }
    }

    private func sleepPill(_ owner: ShiftOwner) -> some View {
        let active = model.activeSleep(for: owner)
        let name = model.settings.names.name(owner)

        return HStack(spacing: 8) {
            Badge(
                symbol: active == nil ? "sun.max.fill" : "moon.zzz.fill",
                tint: active == nil ? Theme.butter : Theme.sleep,
                size: 32
            )
            VStack(alignment: .leading, spacing: 1) {
                Text(name)
                    .font(Theme.label(10.5, weight: .bold))
                    .foregroundStyle(Theme.inkFaint)
                    .lineLimit(1)
                Text(active.map { TimeText.minutesLabel($0.minutes(asOf: Date())) } ?? "起きてる")
                    .font(Theme.label(12, weight: .bold))
                    .foregroundStyle(active == nil ? Theme.inkSoft : Theme.sleep)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
        }
    }

    // MARK: 合図

    private func sosBanner(_ alert: SOSAlert) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 8) {
                Badge(symbol: "hand.raised.fill", tint: Theme.alert, size: 30)
                Text("\(model.settings.names.name(alert.owner))から合図")
                    .font(Theme.label(13, weight: .bold))
                    .foregroundStyle(Theme.alert)
                Spacer(minLength: 0)
            }
            Text("「\(alert.message)」")
                .font(Theme.label(12))
                .foregroundStyle(Theme.inkSoft)
            HStack(spacing: 14) {
                QuietButton(title: "引き受けた", symbol: "checkmark", tint: Theme.ink) {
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
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Theme.alertSoft)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(Theme.alert.opacity(0.30), lineWidth: 1)
        )
    }

    // MARK: メモ

    private var recentMemoSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionMark(text: "さいきんの引き継ぎ", symbol: "text.bubble.fill")

            Card(padding: 16) {
                VStack(alignment: .leading, spacing: 10) {
                    if model.recentMemos.isEmpty {
                        HStack(spacing: 8) {
                            Badge(symbol: "pencil", tint: Theme.coral, size: 30)
                            Text("まだありません。交代のときにひとこと残せます。")
                                .font(Theme.label(11.5))
                                .foregroundStyle(Theme.inkFaint)
                                .fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 0)
                        }
                    } else {
                        ForEach(model.recentMemos.prefix(3)) { memo in
                            HStack(alignment: .top, spacing: 8) {
                                Badge(
                                    symbol: "person.fill",
                                    tint: Theme.parent(memo.author),
                                    size: 26
                                )
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(memo.text)
                                        .font(Theme.label(12.5, weight: .medium))
                                        .foregroundStyle(Theme.ink)
                                        .lineLimit(1)
                                    Text("\(model.settings.names.shortLabel(memo.author))・\(TimeText.stamp(memo.createdAt, now: Date()))")
                                        .font(Theme.label(9.5))
                                        .foregroundStyle(Theme.inkFaint)
                                        .lineLimit(1)
                                }
                                Spacer(minLength: 0)
                            }
                        }

                        Hairline()

                        QuietButton(title: "ぜんぶ見る", symbol: "chevron.right") {
                            NotificationCenter.default.post(name: .yoruOpenMemo, object: nil)
                        }
                    }
                }
            }
        }
    }
}
