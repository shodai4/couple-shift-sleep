import SwiftUI
import YoruBatonCore

/// はじめて開いたときの画面。呼び名と夜のシフトを、その場で決められる。
struct OnboardingView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss

    @State private var firstName = "パパ"
    @State private var secondName = "ママ"
    @State private var mySide: ShiftOwner = .first
    @State private var preset: ShiftPreset = ShiftPreset.all[0]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                hero
                namesCard
                sideCard
                shiftCard
                footer
            }
            .padding(.horizontal, 20)
            .padding(.top, 28)
            .padding(.bottom, 24)
        }
        .background(
            LinearGradient(
                colors: [Theme.coralSoft, Theme.bg, Theme.bg],
                startPoint: .top,
                endPoint: .center
            )
            .ignoresSafeArea()
        )
        .scrollIndicators(.hidden)
        .scrollDismissesKeyboard(.interactively)
    }

    // MARK: 上

    private var hero: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: -8) {
                Badge(symbol: "moon.stars.fill", tint: Theme.coral, size: 54)
                    .overlay(Circle().strokeBorder(Theme.bg, lineWidth: 3))
                Badge(symbol: "heart.fill", tint: Theme.pink, size: 40)
                    .overlay(Circle().strokeBorder(Theme.bg, lineWidth: 3))
                    .offset(y: 10)
                Spacer(minLength: 0)
            }

            Text("よるバトンを\nはじめよう")
                .font(Theme.title(28))
                .foregroundStyle(Theme.ink)
                .lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)

            Text("夜のシフトを決めると、いま誰の番か、次の交代まであと何分かがすぐ分かります。")
                .font(Theme.label(12.5))
                .foregroundStyle(Theme.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.bottom, 4)
    }

    // MARK: 呼び名

    private var namesCard: some View {
        Card(padding: 16) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 7) {
                    Badge(symbol: "person.2.fill", tint: Theme.blue, size: 26)
                    Text("ふたりの呼び名")
                        .font(Theme.heading(13))
                        .foregroundStyle(Theme.ink)
                    Spacer(minLength: 0)
                }

                nameField(placeholder: "パパ", text: $firstName, side: .first)
                nameField(placeholder: "ママ", text: $secondName, side: .second)

                Text("あとから設定で変えられます。")
                    .font(Theme.label(9.5))
                    .foregroundStyle(Theme.inkFaint)
            }
        }
    }

    private func nameField(placeholder: String, text: Binding<String>, side: ShiftOwner) -> some View {
        HStack(spacing: 9) {
            Circle()
                .fill(Theme.parent(side))
                .frame(width: 10, height: 10)
            TextField(placeholder, text: text)
                .font(Theme.label(13, weight: .medium))
                .foregroundStyle(Theme.ink)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.done)
                .padding(.horizontal, 12)
                .padding(.vertical, 11)
                .background(
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .fill(Theme.surfaceSoft)
                )
        }
    }

    // MARK: この端末

    private var sideCard: some View {
        Card(padding: 16) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 7) {
                    Badge(symbol: "iphone", tint: Theme.coral, size: 26)
                    Text("この端末はどちら？")
                        .font(Theme.heading(13))
                        .foregroundStyle(Theme.ink)
                    Spacer(minLength: 0)
                }

                HStack(spacing: 8) {
                    Chip(title: firstName.isEmpty ? "パパ" : firstName, isSelected: mySide == .first, symbol: "moon.fill") {
                        mySide = .first
                    }
                    Chip(title: secondName.isEmpty ? "ママ" : secondName, isSelected: mySide == .second, symbol: "heart.fill") {
                        mySide = .second
                    }
                    Spacer(minLength: 0)
                }

                Text("記録の書き手がこの人になります。")
                    .font(Theme.label(9.5))
                    .foregroundStyle(Theme.inkFaint)
            }
        }
    }

    // MARK: シフト

    private var shiftCard: some View {
        Card(padding: 16, tint: Theme.coral) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 7) {
                    Badge(symbol: "clock.fill", tint: Theme.coral, size: 26)
                    Text("夜のシフト")
                        .font(Theme.heading(13))
                        .foregroundStyle(Theme.ink)
                    Spacer(minLength: 0)
                }

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 7) {
                        ForEach(ShiftPreset.all) { item in
                            Chip(title: item.title, isSelected: preset.id == item.id) {
                                preset = item
                            }
                        }
                    }
                    .padding(.vertical, 1)
                }

                VStack(alignment: .leading, spacing: 8) {
                    ForEach(preset.schedule.segments) { segment in
                        HStack(alignment: .center, spacing: 8) {
                            Circle()
                                .fill(segment.owner == .both ? Theme.mint : Theme.parent(segment.owner))
                                .frame(width: 8, height: 8)
                            Text(name(of: segment.owner))
                                .font(Theme.label(11.5, weight: .semibold))
                                .foregroundStyle(segment.owner == .both ? Theme.inkFaint : Theme.ink)
                                .frame(width: 46, alignment: .leading)
                                .lineLimit(1)
                            Text("\(TimeText.clock(minuteOfDay: segment.startMinute))〜\(TimeText.clock(minuteOfDay: segment.endMinute))")
                                .font(Theme.number(11.5, weight: .medium))
                                .foregroundStyle(Theme.inkSoft)
                            Spacer(minLength: 4)
                            Text(TimeText.minutesLabel(segment.durationMinutes))
                                .font(Theme.label(10))
                                .foregroundStyle(Theme.inkFaint)
                        }
                    }
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(Theme.surfaceSoft)
                )

                Text("はじまりから交代までが1人目、交代からおわりまでが2人目、それ以外は「ふたりで」です。")
                    .font(Theme.label(9.5))
                    .foregroundStyle(Theme.inkFaint)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func name(of owner: ShiftOwner) -> String {
        switch owner {
        case .first: return firstName.isEmpty ? "パパ" : firstName
        case .second: return secondName.isEmpty ? "ママ" : secondName
        case .both: return "ふたりで"
        }
    }

    // MARK: 下

    private var footer: some View {
        VStack(spacing: 12) {
            PrimaryButton(title: "これで始める", symbol: "checkmark", height: 52) {
                model.finishOnboarding(
                    names: firstName,
                    second: secondName,
                    mySide: mySide,
                    preset: preset
                )
                dismiss()
            }

            Button {
                model.skipOnboarding()
                dismiss()
            } label: {
                Text("あとで設定する（標準のシフトで始める）")
                    .font(Theme.label(12, weight: .semibold))
                    .foregroundStyle(Theme.inkSoft)
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Text("通知や、ふたりのつながりは、あとから設定で。")
                .font(Theme.label(9.5))
                .foregroundStyle(Theme.inkFaint)
        }
        .padding(.top, 4)
    }
}
