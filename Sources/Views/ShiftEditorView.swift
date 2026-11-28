import SwiftUI
import YoruBatonCore

/// 夜のはじまり・交代・おわりの3つの時刻から、2交代を組み立てる。
/// 残りの時間は「ふたりで」になる。
struct ShiftEditorView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss

    @State private var start = 21 * 60
    @State private var handoff = 2 * 60
    @State private var end = 7 * 60

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    presets
                    Card(padding: 16) {
                        VStack(alignment: .leading, spacing: 16) {
                            timeEditor("はじまり", symbol: "play.fill", tint: Theme.blue, value: $start)
                            Hairline()
                            timeEditor("交代", symbol: "arrow.left.arrow.right", tint: Theme.pink, value: $handoff)
                            Hairline()
                            timeEditor("おわり", symbol: "flag.fill", tint: Theme.mint, value: $end)
                        }
                    }
                    preview
                    note
                }
                .padding(.horizontal, 18)
                .padding(.top, 12)
                .padding(.bottom, 24)
            }
            .background(Theme.bg)
            .scrollIndicators(.hidden)
            .navigationTitle("シフト")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("やめる") { dismiss() }
                        .foregroundStyle(Theme.inkSoft)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("決める") {
                        model.applyShift(startMinute: start, handoffMinute: handoff, endMinute: end)
                        dismiss()
                    }
                    .font(Theme.label(14, weight: .bold))
                    .disabled(!isValid)
                    .foregroundStyle(isValid ? Theme.coralDeep : Theme.inkFaint)
                }
            }
            .toolbarBackground(Theme.bg, for: .navigationBar)
        }
        .onAppear(perform: loadCurrent)
    }

    private func loadCurrent() {
        guard let firstSegment = model.settings.schedule.segments.first(where: { $0.owner == .first }),
              let secondSegment = model.settings.schedule.segments.first(where: { $0.owner == .second }) else {
            return
        }
        start = firstSegment.startMinute
        handoff = secondSegment.startMinute
        end = (secondSegment.startMinute + secondSegment.durationMinutes) % 1440
    }

    // MARK: プリセット

    private var presets: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionMark(text: "よくある形", symbol: "sparkles", tint: Theme.coral)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(ShiftPreset.all) { item in
                        Chip(title: item.title, isSelected: isCurrent(item)) {
                            start = item.startMinute
                            handoff = item.handoffMinute
                            end = item.endMinute
                        }
                    }
                }
                .padding(.vertical, 1)
            }
        }
    }

    private func isCurrent(_ preset: ShiftPreset) -> Bool {
        start == preset.startMinute && handoff == preset.handoffMinute && end == preset.endMinute
    }

    // MARK: 時刻

    private func timeEditor(_ title: String, symbol: String, tint: Color, value: Binding<Int>) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 7) {
                Badge(symbol: symbol, tint: tint, size: 26)
                Text(title)
                    .font(Theme.label(12.5, weight: .semibold))
                    .foregroundStyle(Theme.inkSoft)
                Spacer(minLength: 4)

                stepButton("−15") {
                    value.wrappedValue = ((value.wrappedValue - 15) % 1440 + 1440) % 1440
                }

                Text(TimeText.clock(minuteOfDay: value.wrappedValue))
                    .font(Theme.number(21, weight: .bold))
                    .foregroundStyle(Theme.ink)
                    .frame(minWidth: 68)
                    .multilineTextAlignment(.center)

                stepButton("+15") {
                    value.wrappedValue = (value.wrappedValue + 15) % 1440
                }
            }

            Slider(
                value: Binding(
                    get: { Double(value.wrappedValue) },
                    set: { value.wrappedValue = Int($0.rounded()) }
                ),
                in: 0...1439,
                step: 15
            )
            .tint(Theme.coral)
        }
        .padding(.vertical, 2)
    }

    private func stepButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(Theme.label(11, weight: .bold))
                .foregroundStyle(Theme.coralDeep)
                .frame(width: 44, height: 30)
                .background(Capsule(style: .continuous).fill(Theme.coralSoft))
        }
        .buttonStyle(.plain)
    }

    // MARK: 仕上がり

    private var preview: some View {
        let schedule = ShiftSchedule.twoShift(
            startMinute: start,
            handoffMinute: handoff,
            endMinute: end
        )
        return VStack(alignment: .leading, spacing: 10) {
            SectionMark(text: "この設定", symbol: "checkmark.circle.fill", tint: Theme.mint)
            Card(padding: 16) {
                VStack(alignment: .leading, spacing: 9) {
                    ForEach(schedule.segments) { segment in
                        HStack(alignment: .center, spacing: 8) {
                            Circle()
                                .fill(segment.owner == .both ? Theme.mint : Theme.parent(segment.owner))
                                .frame(width: 8, height: 8)
                            Text(model.settings.names.name(segment.owner))
                                .font(Theme.label(12, weight: .semibold))
                                .foregroundStyle(segment.owner == .both ? Theme.inkFaint : Theme.inkSoft)
                                .frame(width: 48, alignment: .leading)
                                .lineLimit(1)
                            Text("\(TimeText.clock(minuteOfDay: segment.startMinute))〜\(TimeText.clock(minuteOfDay: segment.endMinute))")
                                .font(Theme.number(12, weight: .medium))
                                .foregroundStyle(Theme.inkSoft)
                            Spacer(minLength: 4)
                            Text(TimeText.minutesLabel(segment.durationMinutes))
                                .font(Theme.label(10.5))
                                .foregroundStyle(Theme.inkFaint)
                        }
                    }
                }
            }
        }
    }

    private var note: some View {
        Text("はじまりから交代までが1人目、交代からおわりまでが2人目、それ以外は「ふたりで」になります。夜に限らず、日中の2交代にも使えます。")
            .font(Theme.label(10.5))
            .foregroundStyle(Theme.inkFaint)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var isValid: Bool {
        let first = ShiftSchedule.forwardMinutes(from: start, to: handoff)
        let second = ShiftSchedule.forwardMinutes(from: handoff, to: end)
        return first > 0 && second > 0 && first + second <= 1440
    }
}
