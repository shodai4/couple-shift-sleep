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
                VStack(alignment: .leading, spacing: 20) {
                    presets
                    timeEditor("はじまり", value: $start)
                    timeEditor("交代", value: $handoff)
                    timeEditor("おわり", value: $end)
                    preview
                    note
                }
                .padding(.horizontal, 18)
                .padding(.top, 14)
                .padding(.bottom, 28)
            }
            .background(Theme.night)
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
                    .disabled(!isValid)
                    .foregroundStyle(isValid ? Theme.moon : Theme.inkFaint)
                }
            }
            .toolbarBackground(Theme.night, for: .navigationBar)
        }
        .preferredColorScheme(.dark)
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
        VStack(alignment: .leading, spacing: 9) {
            SectionMark(text: "よくある形")
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(ShiftPreset.all) { preset in
                        Chip(title: preset.title, isSelected: isCurrent(preset)) {
                            start = preset.startMinute
                            handoff = preset.handoffMinute
                            end = preset.endMinute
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

    private func timeEditor(_ title: String, value: Binding<Int>) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 6) {
                Text(title)
                    .font(Theme.label(12))
                    .foregroundStyle(Theme.inkSoft)
                Spacer(minLength: 4)

                stepButton("−15") {
                    value.wrappedValue = ((value.wrappedValue - 15) % 1440 + 1440) % 1440
                }

                Text(TimeText.clock(minuteOfDay: value.wrappedValue))
                    .font(Theme.number(20, weight: .medium))
                    .foregroundStyle(Theme.ink)
                    .frame(minWidth: 62)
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
            .tint(Theme.moon)
        }
        .padding(.vertical, 2)
    }

    private func stepButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(Theme.label(11))
                .foregroundStyle(Theme.inkSoft)
                .frame(width: 40, height: 28)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(Theme.surfaceHigh)
                )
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
        return VStack(alignment: .leading, spacing: 9) {
            SectionMark(text: "この設定")
            ForEach(schedule.segments) { segment in
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(model.settings.names.name(segment.owner))
                        .font(Theme.label(12))
                        .foregroundStyle(segment.owner == .both ? Theme.inkFaint : Theme.inkSoft)
                        .frame(width: 46, alignment: .leading)
                    Text("\(TimeText.clock(minuteOfDay: segment.startMinute))〜\(TimeText.clock(minuteOfDay: segment.endMinute))")
                        .font(Theme.number(12, weight: .regular))
                        .foregroundStyle(Theme.inkSoft)
                    Spacer(minLength: 4)
                    Text(TimeText.minutesLabel(segment.durationMinutes))
                        .font(Theme.label(11))
                        .foregroundStyle(Theme.inkFaint)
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
