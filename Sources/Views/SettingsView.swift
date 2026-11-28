import SwiftUI
import YoruBatonCore

/// 呼び名、シフト、通知、外部の記録、Pro、このアプリについて。
struct SettingsView: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var pro: ProStore
    @EnvironmentObject private var piyoLog: PiyoLogService

    @State private var firstName = ""
    @State private var secondName = ""
    @State private var showShift = false
    @State private var showPairing = false

    @State private var piyoURL = ""
    @State private var isEditingPiyoURL = false
    @State private var isTestingPiyo = false
    @State private var piyoTestMessage: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                header
                peopleSection
                shiftSection
                notificationSection
                piyoLogSection
                proSection
                aboutSection
            }
            .padding(.horizontal, 18)
            .padding(.top, 10)
            .padding(.bottom, 20)
        }
        .background(Theme.bg)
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

    // MARK: 見出し

    private var header: some View {
        HStack(alignment: .center, spacing: 12) {
            Badge(symbol: "gearshape.fill", tint: Theme.coral, size: 44)
            VStack(alignment: .leading, spacing: 2) {
                Text("設定")
                    .font(Theme.label(11, weight: .bold))
                    .foregroundStyle(Theme.coralDeep)
                Text("ふたりで使うために")
                    .font(Theme.title(20))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            Spacer(minLength: 0)
        }
    }

    // MARK: ふたり

    private var peopleSection: some View {
        VStack(alignment: .leading, spacing: 11) {
            SectionMark(text: "ふたり", symbol: "person.2.fill", tint: Theme.blue)

            Card(padding: 16) {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 8) {
                        Badge(symbol: "iphone", tint: Theme.coral, size: 28)
                        Text("この端末は")
                            .font(Theme.label(12, weight: .semibold))
                            .foregroundStyle(Theme.inkSoft)
                        Spacer(minLength: 4)
                        Chip(
                            title: firstName.isEmpty ? "パパ" : firstName,
                            isSelected: model.mySide == .first,
                            symbol: "moon.fill"
                        ) {
                            model.setMySide(.first)
                        }
                        Chip(
                            title: secondName.isEmpty ? "ママ" : secondName,
                            isSelected: model.mySide == .second,
                            symbol: "heart.fill"
                        ) {
                            model.setMySide(.second)
                        }
                    }

                    nameField(label: "1人目", text: $firstName, side: .first)
                    nameField(label: "2人目", text: $secondName, side: .second)

                    Hairline()

                    Button {
                        showPairing = true
                    } label: {
                        HStack(spacing: 9) {
                            Badge(symbol: "link", tint: Theme.mint, size: 28)
                            Text("つながり")
                                .font(Theme.label(12.5, weight: .semibold))
                                .foregroundStyle(Theme.ink)
                            Spacer(minLength: 4)
                            Text(model.pairCode.map { PairCode.masked($0) } ?? "この端末だけ")
                                .font(Theme.label(11))
                                .foregroundStyle(Theme.inkFaint)
                            Image(systemName: "chevron.right")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(Theme.inkFaint)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func nameField(label: String, text: Binding<String>, side: ShiftOwner) -> some View {
        HStack(spacing: 9) {
            Badge(symbol: "person.fill", tint: Theme.parent(side), size: 26)
            Text(label)
                .font(Theme.label(11, weight: .semibold))
                .foregroundStyle(Theme.inkSoft)
                .frame(width: 40, alignment: .leading)
            TextField("", text: text)
                .font(Theme.label(13, weight: .medium))
                .foregroundStyle(Theme.ink)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.done)
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(Theme.surfaceSoft)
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
            SectionMark(text: "シフト", symbol: "clock.fill", tint: Theme.coral)

            Card(padding: 16) {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(model.settings.schedule.segments) { segment in
                        HStack(alignment: .center, spacing: 9) {
                            Circle()
                                .fill(segment.owner == .both ? Theme.mint : Theme.parent(segment.owner))
                                .frame(width: 8, height: 8)
                            Text(model.settings.names.name(segment.owner))
                                .font(Theme.label(12, weight: .semibold))
                                .foregroundStyle(segment.owner == .both ? Theme.inkFaint : Theme.ink)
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

                    QuietButton(title: "シフトを変える", symbol: "slider.horizontal.3") {
                        showShift = true
                    }
                    .padding(.top, 2)
                }
            }
        }
    }

    // MARK: 通知

    private var notificationSection: some View {
        VStack(alignment: .leading, spacing: 11) {
            SectionMark(text: "通知", symbol: "bell.fill", tint: Theme.butter)

            Card(padding: 16) {
                VStack(alignment: .leading, spacing: 10) {
                    Toggle(isOn: notificationBinding) {
                        Text("交代の時刻に知らせる")
                            .font(Theme.label(12.5, weight: .semibold))
                            .foregroundStyle(Theme.ink)
                    }
                    .tint(Theme.coral)

                    if model.settings.notificationsEnabled {
                        Hairline()
                        Text("事前に知らせる")
                            .font(Theme.label(10.5, weight: .semibold))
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
    }

    private var notificationBinding: Binding<Bool> {
        Binding(
            get: { model.settings.notificationsEnabled },
            set: { model.setNotifications(enabled: $0) }
        )
    }

    // MARK: 外部の育児記録

    private var piyoLogSection: some View {
        VStack(alignment: .leading, spacing: 11) {
            SectionMark(text: "外部の育児記録", symbol: "antenna.radiowaves.left.and.right", tint: Theme.mint)

            Card(padding: 16, tint: Theme.mint) {
                VStack(alignment: .leading, spacing: 12) {
                    Text("ぴよログ（外部サービス）のデータフィードURLを貼ると、引き継ぎタブに直近のミルク・母乳・睡眠・おむつが表示されます。URLはこの端末のキーチェーンにだけ保存します。")
                        .font(Theme.label(11))
                        .foregroundStyle(Theme.inkSoft)
                        .fixedSize(horizontal: false, vertical: true)

                    if piyoLog.isConfigured && !isEditingPiyoURL {
                        HStack(spacing: 9) {
                            Badge(symbol: "checkmark.seal.fill", tint: Theme.mint, size: 28)
                            VStack(alignment: .leading, spacing: 1) {
                                Text("設定済み")
                                    .font(Theme.label(12, weight: .semibold))
                                    .foregroundStyle(Theme.ink)
                                Text(piyoLog.maskedURL)
                                    .font(Theme.label(9.5))
                                    .foregroundStyle(Theme.inkFaint)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.8)
                            }
                            Spacer(minLength: 0)
                        }

                        Text(piyoLog.statusText)
                            .font(Theme.label(10.5))
                            .foregroundStyle(Theme.inkFaint)
                            .fixedSize(horizontal: false, vertical: true)

                        HStack(spacing: 12) {
                            QuietButton(title: piyoLog.isLoading ? "取得中…" : "いま取得", symbol: "arrow.clockwise", tint: Theme.mint) {
                                Task { await piyoLog.refresh(force: true) }
                            }
                            QuietButton(title: "貼り替え", symbol: "pencil", tint: Theme.inkSoft) {
                                piyoURL = ""
                                piyoTestMessage = nil
                                isEditingPiyoURL = true
                            }
                            QuietButton(title: "解除", symbol: "trash", tint: Theme.alert) {
                                piyoLog.clear()
                                piyoTestMessage = nil
                            }
                            Spacer(minLength: 0)
                        }
                    } else {
                        TextField("https://feed.piyolog.com/v1/feed/…", text: $piyoURL)
                            .keyboardType(.URL)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .font(Theme.label(11.5))
                            .foregroundStyle(Theme.ink)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 11)
                            .background(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(Theme.surfaceSoft)
                            )

                        HStack(spacing: 10) {
                            ActionButton(
                                title: isTestingPiyo ? "確認中…" : "テスト取得",
                                symbol: "bolt.horizontal.fill",
                                tint: Theme.mint,
                                background: Theme.mintSoft,
                                height: 44
                            ) {
                                runPiyoTest()
                            }
                            .disabled(isTestingPiyo || piyoURL.isEmpty)

                            ActionButton(
                                title: "保存して取得",
                                symbol: "square.and.arrow.down.fill",
                                tint: .white,
                                background: Theme.coral,
                                height: 44
                            ) {
                                savePiyoURL()
                            }
                            .disabled(piyoURL.isEmpty)
                        }

                        if let piyoTestMessage {
                            Text(piyoTestMessage)
                                .font(Theme.label(10.5))
                                .foregroundStyle(Theme.inkSoft)
                                .fixedSize(horizontal: false, vertical: true)
                        }

                        if isEditingPiyoURL && piyoLog.isConfigured {
                            QuietButton(title: "やめる", tint: Theme.inkFaint) {
                                piyoURL = ""
                                piyoTestMessage = nil
                                isEditingPiyoURL = false
                            }
                        }
                    }

                    Hairline()

                    Text("外部育児記録データフィード連携（ぴよログ形式）。ぴよログは外部サービスの名称で、本アプリは同サービスおよび提供会社とは関係ありません。")
                        .font(Theme.label(9))
                        .foregroundStyle(Theme.inkFaint)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private func savePiyoURL() {
        guard piyoLog.save(piyoURL) else {
            piyoTestMessage = piyoLog.message
            return
        }
        piyoURL = ""
        piyoTestMessage = nil
        isEditingPiyoURL = false
        model.show("データフィードをつなぎました")
        Task { await piyoLog.refresh(force: true) }
    }

    private func runPiyoTest() {
        let candidate = piyoURL
        isTestingPiyo = true
        piyoTestMessage = nil
        Task { @MainActor in
            let message = await piyoLog.testConnection(candidate)
            piyoTestMessage = message
            isTestingPiyo = false
        }
    }

    // MARK: Pro

    private var proSection: some View {
        VStack(alignment: .leading, spacing: 11) {
            SectionMark(text: "Pro", symbol: "sparkles", tint: Theme.coral)

            Card(padding: 16) {
                VStack(alignment: .leading, spacing: 11) {
                    Text("ふたりの同期、ロック画面を含むすべてのウィジェット、30日の記録。買い切りです。")
                        .font(Theme.label(11.5))
                        .foregroundStyle(Theme.inkSoft)
                        .fixedSize(horizontal: false, vertical: true)

                    if model.proUnlocked {
                        HStack(spacing: 6) {
                            Badge(symbol: "checkmark.seal.fill", tint: Theme.coral, size: 26)
                            Text("使えます")
                                .font(Theme.label(12.5, weight: .bold))
                                .foregroundStyle(Theme.coralDeep)
                            if model.settings.proPreview && !pro.isPurchased {
                                Text("プレビュー")
                                    .font(Theme.label(10))
                                    .foregroundStyle(Theme.inkFaint)
                            }
                            Spacer(minLength: 0)
                        }
                    } else {
                        PrimaryButton(
                            title: pro.displayPrice.map { "Pro を買う（\($0)）" } ?? "Pro を買う",
                            symbol: "sparkles"
                        ) {
                            Task { await pro.purchase() }
                        }
                        .disabled(pro.isLoading)
                    }

                    HStack(spacing: 14) {
                        QuietButton(title: "購入を復元", symbol: "arrow.clockwise", tint: Theme.inkSoft) {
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
                                    .font(Theme.label(12.5, weight: .semibold))
                                    .foregroundStyle(Theme.ink)
                                Text("この端末だけで全機能を試す。ストア版では出ません。")
                                    .font(Theme.label(10))
                                    .foregroundStyle(Theme.inkFaint)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        .tint(Theme.coral)
                    }
                }
            }
        }
    }

    // MARK: このアプリ

    private var aboutSection: some View {
        VStack(alignment: .leading, spacing: 11) {
            SectionMark(text: "このアプリ", symbol: "info.circle.fill", tint: Theme.inkFaint)

            Card(padding: 16) {
                VStack(alignment: .leading, spacing: 11) {
                    HStack(spacing: 8) {
                        Text("版")
                            .font(Theme.label(12))
                            .foregroundStyle(Theme.inkSoft)
                        Spacer(minLength: 4)
                        Text(versionText)
                            .font(Theme.number(11, weight: .medium))
                            .foregroundStyle(Theme.inkFaint)
                    }

                    HStack(spacing: 16) {
                        Link("プライバシー", destination: AppLinks.privacy)
                            .font(Theme.label(11, weight: .semibold))
                            .foregroundStyle(Theme.inkSoft)
                        Link("サポート", destination: AppLinks.support)
                            .font(Theme.label(11, weight: .semibold))
                            .foregroundStyle(Theme.inkSoft)
                        Link("利用規約", destination: AppLinks.terms)
                            .font(Theme.label(11, weight: .semibold))
                            .foregroundStyle(Theme.inkSoft)
                        Spacer(minLength: 0)
                    }

                    Text("このアプリは医療の助言ではありません。つらいときは、かかりつけの医師や地域の相談窓口にご相談ください。")
                        .font(Theme.label(9.5))
                        .foregroundStyle(Theme.inkFaint)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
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
