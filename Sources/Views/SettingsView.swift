import SwiftUI
import YoruBatonCore

/// 呼び名、シフト、通知、Pro、このアプリについて。
struct SettingsView: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var pro: ProStore

    @State private var firstName = ""
    @State private var secondName = ""
    @State private var showShift = false
    @State private var showPairing = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                peopleSection
                shiftSection
                notificationSection
                proSection
                aboutSection
            }
            .padding(.horizontal, 18)
            .padding(.top, 16)
            .padding(.bottom, 32)
        }
        .background(Theme.night)
        .scrollIndicators(.hidden)
        .scrollDismissesKeyboard(.interactively)
        .onAppear {
            firstName = model.settings.names.first
            secondName = model.settings.names.second
        }
        .sheet(isPresented: $showShift) {
            ShiftEditorView()
                .environmentObject(model)
        }
        .sheet(isPresented: $showPairing) {
            PairingView()
                .environmentObject(model)
        }
    }

    // MARK: ふたり

    private var peopleSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionMark(text: "ふたり")

            HStack(spacing: 8) {
                Text("この端末は")
                    .font(Theme.label(12))
                    .foregroundStyle(Theme.inkSoft)
                Spacer(minLength: 4)
                Chip(title: firstName.isEmpty ? "パパ" : firstName, isSelected: model.mySide == .first) {
                    model.setMySide(.first)
                }
                Chip(title: secondName.isEmpty ? "ママ" : secondName, isSelected: model.mySide == .second) {
                    model.setMySide(.second)
                }
            }

            nameField(label: "呼び名", text: $firstName, side: .first)
            nameField(label: "", text: $secondName, side: .second)

            Hairline()

            Button {
                showPairing = true
            } label: {
                HStack(spacing: 8) {
                    Text("つながり")
                        .font(Theme.label(12.5))
                        .foregroundStyle(Theme.ink)
                    Spacer(minLength: 4)
                    Text(model.pairCode.map { PairCode.masked($0) } ?? "この端末だけ")
                        .font(Theme.label(11.5))
                        .foregroundStyle(Theme.inkFaint)
                    Text("›")
                        .font(Theme.label(14))
                        .foregroundStyle(Theme.inkFaint)
                }
                .padding(.vertical, 6)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }

    private func nameField(label: String, text: Binding<String>, side: ShiftOwner) -> some View {
        HStack(spacing: 10) {
            Text(label)
                .font(Theme.label(12))
                .foregroundStyle(Theme.inkSoft)
                .frame(width: 44, alignment: .leading)
            TextField("", text: text)
                .font(Theme.label(13))
                .foregroundStyle(Theme.ink)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.done)
                .padding(.horizontal, 10)
                .padding(.vertical, 9)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Theme.surfaceHigh)
                )
                .onChange(of: text.wrappedValue) { _, newValue in
                    commitNames(side: side, value: newValue)
                }
        }
    }

    private func commitNames(side: ShiftOwner, value: String) {
        if side == .first {
            model.setNames(first: value, second: secondName)
        } else {
            model.setNames(first: firstName, second: value)
        }
    }

    // MARK: シフト

    private var shiftSection: some View {
        VStack(alignment: .leading, spacing: 11) {
            SectionMark(text: "シフト")

            ForEach(model.settings.schedule.segments) { segment in
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(model.settings.names.name(segment.owner))
                        .font(Theme.label(12.5))
                        .foregroundStyle(segment.owner == .both ? Theme.inkFaint : Theme.ink)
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

            QuietButton(title: "シフトを変える", tint: Theme.moon) {
                showShift = true
            }
        }
    }

    // MARK: 通知

    private var notificationSection: some View {
        VStack(alignment: .leading, spacing: 11) {
            SectionMark(text: "通知")

            Toggle(isOn: notificationBinding) {
                Text("交代の時刻に知らせる")
                    .font(Theme.label(12.5))
                    .foregroundStyle(Theme.ink)
            }
            .tint(Theme.moon)

            if model.settings.notificationsEnabled {
                VStack(alignment: .leading, spacing: 8) {
                    Text("事前に知らせる")
                        .font(Theme.label(11))
                        .foregroundStyle(Theme.inkFaint)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 7) {
                            Chip(title: "なし", isSelected: model.settings.preNoticeMinutes == nil) {
                                model.setPreNotice(nil)
                            }
                            ForEach(AppSettings.preNoticeChoices, id: \.self) { minutes in
                                Chip(title: "\(minutes)分前", isSelected: model.settings.preNoticeMinutes == minutes) {
                                    model.setPreNotice(minutes)
                                }
                            }
                        }
                        .padding(.vertical, 1)
                    }
                }
            }
        }
    }

    private var notificationBinding: Binding<Bool> {
        Binding(
            get: { model.settings.notificationsEnabled },
            set: { model.setNotifications(enabled: $0) }
        )
    }

    // MARK: Pro

    private var proSection: some View {
        VStack(alignment: .leading, spacing: 11) {
            SectionMark(text: "Pro")

            Text("ふたりの同期、ロック画面を含むすべてのウィジェット、30日の記録。買い切りです。")
                .font(Theme.label(11.5))
                .foregroundStyle(Theme.inkSoft)
                .fixedSize(horizontal: false, vertical: true)

            if model.proUnlocked {
                HStack(spacing: 6) {
                    Text("使えます")
                        .font(Theme.label(12.5, weight: .medium))
                        .foregroundStyle(Theme.moon)
                    if model.settings.proPreview && !pro.isPurchased {
                        Text("プレビュー")
                            .font(Theme.label(10))
                            .foregroundStyle(Theme.inkFaint)
                    }
                }
            } else {
                ActionButton(title: pro.displayPrice.map { "Pro を買う（\($0)）" } ?? "Pro を買う", tint: Theme.ink) {
                    Task { await pro.purchase() }
                }
                .disabled(pro.isLoading)
            }

            HStack(spacing: 14) {
                QuietButton(title: "購入を復元") {
                    Task { await pro.restore() }
                }
                if let message = pro.message {
                    Text(message)
                        .font(Theme.label(10.5))
                        .foregroundStyle(Theme.alert)
                        .lineLimit(2)
                        .onTapGesture { pro.clearMessage() }
                }
                Spacer(minLength: 0)
            }

            if model.canShowProPreview {
                Hairline()
                Toggle(isOn: Binding(
                    get: { model.settings.proPreview },
                    set: { model.setProPreview($0) }
                )) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Proプレビュー")
                            .font(Theme.label(12.5))
                            .foregroundStyle(Theme.ink)
                        Text("この端末だけで全機能を試す。ストア版では出ません。")
                            .font(Theme.label(10))
                            .foregroundStyle(Theme.inkFaint)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .tint(Theme.moon)
            }
        }
    }

    // MARK: このアプリ

    private var aboutSection: some View {
        VStack(alignment: .leading, spacing: 11) {
            SectionMark(text: "このアプリ")

            HStack(spacing: 8) {
                Text("版")
                    .font(Theme.label(12))
                    .foregroundStyle(Theme.inkSoft)
                Spacer(minLength: 4)
                Text(versionText)
                    .font(Theme.number(11.5, weight: .regular))
                    .foregroundStyle(Theme.inkFaint)
            }

            HStack(spacing: 16) {
                Link("プライバシー", destination: AppLinks.privacy)
                    .font(Theme.label(11.5))
                    .foregroundStyle(Theme.inkSoft)
                Link("サポート", destination: AppLinks.support)
                    .font(Theme.label(11.5))
                    .foregroundStyle(Theme.inkSoft)
                Link("利用規約", destination: AppLinks.terms)
                    .font(Theme.label(11.5))
                    .foregroundStyle(Theme.inkSoft)
                Spacer(minLength: 0)
            }

            Text("このアプリは医療の助言ではありません。つらいときは、かかりつけの医師や地域の相談窓口にご相談ください。")
                .font(Theme.label(10))
                .foregroundStyle(Theme.inkFaint)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 2)
        }
    }

    private var versionText: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(version)（\(build)）"
    }
}

// MARK: - リンク

enum AppLinks {
    static let base = "https://shodai4.github.io/couple-shift-sleep"
    static let privacy = URL(string: "\(base)/privacy.html") ?? URL(string: "https://shodai4.github.io")!
    static let support = URL(string: "\(base)/support.html") ?? URL(string: "https://shodai4.github.io")!
    static let terms = URL(string: "\(base)/terms.html") ?? URL(string: "https://shodai4.github.io")!
}
