import SwiftUI
import YoruBatonCore

/// 外部育児記録データフィード（ぴよログ形式）の直近の記録。
///
/// 他社の公式アプリと誤解されないよう、名前は「外部」をはっきり出す。
struct PiyoLogCard: View {
    @ObservedObject var service: PiyoLogService
    var onOpenSettings: () -> Void

    var body: some View {
        Card(padding: 16, tint: Theme.mint) {
            VStack(alignment: .leading, spacing: 12) {
                header

                if service.isConfigured {
                    configuredBody
                } else {
                    guide
                }

                footer
            }
        }
        .task {
            await service.refreshIfNeeded()
        }
    }

    // MARK: 見出し

    private var header: some View {
        HStack(spacing: 10) {
            Badge(symbol: "antenna.radiowaves.left.and.right", tint: Theme.mint, size: 36)
            VStack(alignment: .leading, spacing: 1) {
                Text("直近の育児記録")
                    .font(Theme.heading(13.5))
                    .foregroundStyle(Theme.ink)
                Text("外部育児記録データフィード連携（ぴよログ形式）")
                    .font(Theme.label(9.5))
                    .foregroundStyle(Theme.inkFaint)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            Spacer(minLength: 0)

            if service.isConfigured {
                Button {
                    Task { await service.refresh() }
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(service.isLoading ? Theme.inkFaint : Theme.mint)
                        .frame(width: 32, height: 32)
                        .background(Circle().fill(Theme.mintSoft))
                }
                .buttonStyle(.plain)
                .disabled(service.isLoading)
                .accessibilityLabel("取り直す")
            }
        }
    }

    // MARK: つながっている

    @ViewBuilder
    private var configuredBody: some View {
        if let summary = service.summary, !summary.isEmpty {
            VStack(alignment: .leading, spacing: 9) {
                if let milk = summary.latestMilk {
                    recordRow(milk)
                }
                if let breast = summary.latestBreastFeeding {
                    recordRow(breast)
                }
                sleepRow(summary)
                if let diaper = summary.latestDiaper {
                    recordRow(diaper)
                }
                if let temperature = summary.latestTemperature {
                    recordRow(temperature)
                }
            }

            if !summary.timeline.isEmpty {
                Hairline()
                VStack(alignment: .leading, spacing: 7) {
                    Text("タイムライン")
                        .font(Theme.label(10, weight: .bold))
                        .foregroundStyle(Theme.inkFaint)
                    ForEach(summary.timeline.prefix(4)) { record in
                        timelineRow(record)
                    }
                }
            }
        } else if service.isLoading {
            statusLine(symbol: "hourglass", text: "記録を取得しています…")
        } else {
            statusLine(
                symbol: "tray",
                text: service.statusText
            )
        }

        if let message = service.message, !message.isEmpty, service.summary != nil {
            Text(message)
                .font(Theme.label(10))
                .foregroundStyle(Theme.alert)
                .fixedSize(horizontal: false, vertical: true)
        }

        HStack(spacing: 8) {
            Text(service.statusText)
                .font(Theme.label(9.5))
                .foregroundStyle(Theme.inkFaint)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
            Spacer(minLength: 0)
            QuietButton(title: "設定", symbol: "gearshape", tint: Theme.mint) {
                onOpenSettings()
            }
        }
    }

    private func recordRow(_ record: PiyoLogRecord) -> some View {
        HStack(spacing: 9) {
            Badge(symbol: PiyoLogStyle.symbol(record.type), tint: PiyoLogStyle.color(record.type), size: 30)
            Text(record.summaryText)
                .font(Theme.label(12.5, weight: .semibold))
                .foregroundStyle(Theme.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
            if let suffix = record.breastFeedingSuffix {
                Text(suffix)
                    .font(Theme.label(9))
                    .foregroundStyle(Theme.inkFaint)
            }
            Spacer(minLength: 4)
            Text(TimeText.ago(record.datetime, now: Date()))
                .font(Theme.label(10, weight: .medium))
                .foregroundStyle(Theme.inkFaint)
                .lineLimit(1)
        }
    }

    private func sleepRow(_ summary: PiyoLogSummary) -> some View {
        let tint = Theme.sleep
        let symbol = summary.isSleeping ? "moon.zzz.fill" : "sun.max.fill"
        let title: String
        let detail: String

        if summary.isSleeping, let started = summary.sleepStartedAt {
            title = "ねんね中"
            detail = "\(TimeText.stamp(started, now: Date())) から \(TimeText.minutesLabel(minutesSince(started)))"
        } else if let woke = summary.lastWakeUpAt {
            title = "起きている"
            detail = "\(TimeText.stamp(woke, now: Date())) おめざめ"
        } else {
            title = "起きている"
            detail = "睡眠の記録はまだありません"
        }

        return HStack(spacing: 9) {
            Badge(symbol: symbol, tint: tint, size: 30)
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(Theme.label(12.5, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                Text(detail)
                    .font(Theme.label(9.5))
                    .foregroundStyle(Theme.inkFaint)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
        }
    }

    private func timelineRow(_ record: PiyoLogRecord) -> some View {
        HStack(spacing: 8) {
            Image(systemName: PiyoLogStyle.symbol(record.type))
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(PiyoLogStyle.color(record.type))
                .frame(width: 18)
            Text(record.summaryText)
                .font(Theme.label(11))
                .foregroundStyle(Theme.inkSoft)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Spacer(minLength: 4)
            Text(PiyoLogStyle.clock(record.datetime))
                .font(Theme.number(10, weight: .medium))
                .foregroundStyle(Theme.inkFaint)
        }
    }

    private func statusLine(symbol: String, text: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: symbol)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Theme.inkFaint)
            Text(text)
                .font(Theme.label(11.5))
                .foregroundStyle(Theme.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(11)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Theme.surfaceSoft)
        )
    }

    // MARK: まだつないでいない

    private var guide: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("ぴよログのデータフィードURLを設定すると、直近のミルク・睡眠・おむつがここに自動表示されます。")
                .font(Theme.label(11.5))
                .foregroundStyle(Theme.inkSoft)
                .fixedSize(horizontal: false, vertical: true)

            ActionButton(
                title: "設定でURLを貼る",
                symbol: "link",
                tint: Theme.mint,
                background: Theme.mintSoft
            ) {
                onOpenSettings()
            }
        }
    }

    // MARK: 下の断り

    private var footer: some View {
        Text("ぴよログは外部サービスの名称です。本アプリは同サービスおよび提供会社とは関係ありません。")
            .font(Theme.label(9))
            .foregroundStyle(Theme.inkFaint)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func minutesSince(_ date: Date) -> Int {
        max(0, Int(Date().timeIntervalSince(date) / 60))
    }
}

// MARK: - 見た目の割り当て

enum PiyoLogStyle {
    static func symbol(_ type: PiyoLogEventType) -> String {
        switch type {
        case .formula: return "drop.fill"
        case .expressedBreastMilk: return "drop.triangle.fill"
        case .breastFeeding: return "heart.fill"
        case .sleep: return "moon.zzz.fill"
        case .wakeUp: return "sun.max.fill"
        case .pee: return "drop.circle.fill"
        case .poop: return "leaf.fill"
        case .temperature: return "thermometer"
        case .memo: return "note.text"
        case .unknown: return "questionmark.circle"
        }
    }

    static func color(_ type: PiyoLogEventType) -> Color {
        switch type {
        case .formula: return Theme.butter
        case .expressedBreastMilk: return Theme.coral
        case .breastFeeding: return Theme.pink
        case .sleep: return Theme.sleep
        case .wakeUp: return Theme.butter
        case .pee: return Theme.mint
        case .poop: return Theme.mint
        case .temperature: return Theme.alert
        case .memo: return Theme.blue
        case .unknown: return Theme.inkFaint
        }
    }

    static func clock(_ date: Date) -> String {
        TimeText.clock(date)
    }
}
