import SwiftUI
import WidgetKit
import YoruBatonCore

/// 当番と、次の交代までの時間。
struct DutyWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "DutyWidget", provider: DutyProvider()) { entry in
            DutyWidgetView(entry: entry)
        }
        .configurationDisplayName("当番と交代まで")
        .description("いまの当番と、次の交代までの時間。")
        .supportedFamilies([
            .systemSmall,
            .systemMedium,
            .accessoryRectangular,
            .accessoryCircular,
            .accessoryInline,
        ])
    }
}

// MARK: - 見た目

struct DutyWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: DutyEntry

    var body: some View {
        content
            .widgetURL(URL(string: "yorubaton://today"))
            .containerBackground(for: .widget) {
                if family == .systemSmall || family == .systemMedium {
                    WidgetTheme.background
                } else {
                    Color.clear
                }
            }
    }

    @ViewBuilder
    private var content: some View {
        switch family {
        case .systemSmall:
            if entry.proUnlocked {
                smallView
            } else {
                smallFreeView
            }
        case .systemMedium:
            if entry.proUnlocked {
                mediumView
            } else {
                lockedView
            }
        case .accessoryRectangular:
            if entry.proUnlocked {
                rectangularView
            } else {
                Text("Proで表示できます")
            }
        case .accessoryCircular:
            if entry.proUnlocked {
                circularView
            } else {
                Image(systemName: "moon")
            }
        case .accessoryInline:
            if entry.proUnlocked {
                Text("\(entry.names.shortLabel(entry.owner))　\(TimeText.clock(entry.handoff)) 交代")
            } else {
                Text("よるバトン")
            }
        default:
            lockedView
        }
    }

    // MARK: ホーム画面

    /// 小さめ。無料でも当番と残り時間は見える。
    private var smallFreeView: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(entry.names.dutyLabel(entry.owner))
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(WidgetTheme.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Spacer(minLength: 0)
            Text(timerInterval: entry.date...entry.handoff, countsDown: true, showsHours: false)
                .font(.system(size: 25, weight: .light, design: .rounded).monospacedDigit())
                .foregroundStyle(WidgetTheme.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text("\(TimeText.clock(entry.handoff)) 交代")
                .font(.system(size: 10))
                .foregroundStyle(WidgetTheme.dim)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    private var smallView: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(entry.isShared ? "ふたりで" : "いまの当番")
                .font(.system(size: 9.5))
                .foregroundStyle(WidgetTheme.faint)
            Text(entry.names.dutyLabel(entry.owner))
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(WidgetTheme.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.65)
            Spacer(minLength: 0)
            Text(timerInterval: entry.date...entry.handoff, countsDown: true, showsHours: false)
                .font(.system(size: 27, weight: .light, design: .rounded).monospacedDigit())
                .foregroundStyle(WidgetTheme.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            HStack(spacing: 4) {
                Text("\(TimeText.clock(entry.handoff)) 交代")
                if let next = entry.nextOwner {
                    Text("・\(entry.names.name(next))")
                }
            }
            .font(.system(size: 9.5))
            .foregroundStyle(WidgetTheme.dim)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    private var mediumView: some View {
        HStack(alignment: .top, spacing: 14) {
            VStack(alignment: .leading, spacing: 3) {
                Text(entry.isShared ? "ふたりで" : "いまの当番")
                    .font(.system(size: 9.5))
                    .foregroundStyle(WidgetTheme.faint)
                Text(entry.names.dutyLabel(entry.owner))
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(WidgetTheme.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Spacer(minLength: 0)
                Text(timerInterval: entry.date...entry.handoff, countsDown: true, showsHours: false)
                    .font(.system(size: 32, weight: .light, design: .rounded).monospacedDigit())
                    .foregroundStyle(WidgetTheme.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Text("\(TimeText.clock(entry.handoff)) に交代")
                    .font(.system(size: 10.5))
                    .foregroundStyle(WidgetTheme.dim)
            }

            VStack(alignment: .leading, spacing: 7) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("次")
                        .font(.system(size: 9))
                        .foregroundStyle(WidgetTheme.faint)
                    Text(entry.nextOwner.map { entry.names.dutyLabel($0) } ?? "—")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(WidgetTheme.dim)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }

                Spacer(minLength: 0)

                Text(entry.paired ? "ふたりで同期" : "この端末だけ")
                    .font(.system(size: 8.5))
                    .foregroundStyle(WidgetTheme.faint)
                    .lineLimit(1)
            }
            .frame(width: 82, alignment: .leading)
        }
    }

    // MARK: ロック画面

    private var rectangularView: some View {
        VStack(alignment: .leading, spacing: 1) {
            HStack(spacing: 3) {
                Image(systemName: "moon.fill")
                    .font(.system(size: 8))
                Text(entry.names.dutyLabel(entry.owner))
                    .font(.system(size: 12.5, weight: .semibold))
                    .lineLimit(1)
            }
            HStack(spacing: 4) {
                Text("\(TimeText.clock(entry.handoff)) まで")
                    .font(.system(size: 10.5))
                Text(timerInterval: entry.date...entry.handoff, countsDown: true, showsHours: false)
                    .font(.system(size: 10.5, design: .rounded).monospacedDigit())
            }
            .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var circularView: some View {
        Gauge(value: min(max(entry.progress, 0), 1)) {
            Image(systemName: "moon")
                .font(.system(size: 8))
        } currentValueLabel: {
            Text(timerInterval: entry.date...entry.handoff, countsDown: true, showsHours: false)
                .font(.system(size: 9, design: .rounded).monospacedDigit())
        }
        .gaugeStyle(.accessoryCircularCapacity)
    }

    // MARK: Proでないとき

    private var lockedView: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("当番と交代まで")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(WidgetTheme.ink)
                .lineLimit(1)
            Text("この大きさは Pro で使えます")
                .font(.system(size: 9.5))
                .foregroundStyle(WidgetTheme.dim)
                .lineLimit(2)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
}
