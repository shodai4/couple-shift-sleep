import SwiftUI
import YoruBatonCore

/// 交代のときに短く渡すメモと、限界の合図の履歴。
///
/// メモは一覧の行を左にスワイプすると削除できる。
struct MemoView: View {
    @EnvironmentObject private var model: AppModel
    @State private var text = ""
    @State private var template: MemoTemplate = .milk
    @FocusState private var isEditing: Bool

    private let rowInsets = EdgeInsets(top: 5, leading: 18, bottom: 5, trailing: 18)

    var body: some View {
        List {
            header
                .listRowInsets(rowInsets)
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)

            composer
                .listRowInsets(rowInsets)
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)

            PiyoLogCard(service: model.piyoLog) {
                NotificationCenter.default.post(name: .yoruOpenSettings, object: nil)
            }
            .listRowInsets(rowInsets)
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)

            memoHeader
                .listRowInsets(rowInsets)
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)

            memoRows

            sosHeader
                .listRowInsets(rowInsets)
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)

            sosRows
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(Theme.bg)
        .scrollDismissesKeyboard(.interactively)
        .environment(\.defaultMinListRowHeight, 1)
    }

    // MARK: 見出し

    private var header: some View {
        HStack(alignment: .center, spacing: 12) {
            Badge(symbol: "text.bubble.fill", tint: Theme.coral, size: 44)
            VStack(alignment: .leading, spacing: 2) {
                Text("引き継ぎ")
                    .font(Theme.label(11, weight: .bold))
                    .foregroundStyle(Theme.coralDeep)
                Text("交代のときのひとこと")
                    .font(Theme.title(20))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            Spacer(minLength: 0)
        }
    }

    // MARK: 書く

    private var composer: some View {
        Card(padding: 16, tint: Theme.coral) {
            VStack(alignment: .leading, spacing: 11) {
                HStack(spacing: 6) {
                    Text("メモを残す")
                        .font(Theme.heading(13.5))
                        .foregroundStyle(Theme.ink)
                    Spacer(minLength: 4)
                    Text("\(model.settings.names.name(model.mySide))として")
                        .font(Theme.label(10))
                        .foregroundStyle(Theme.inkFaint)
                        .lineLimit(1)
                }

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 7) {
                        ForEach(MemoTemplate.allCases, id: \.self) { item in
                            Chip(
                                title: item.label,
                                isSelected: template == item,
                                symbol: templateSymbol(item)
                            ) {
                                template = item
                                text = item.prefix
                                isEditing = true
                            }
                        }
                    }
                    .padding(.vertical, 1)
                }

                TextField("ひとこと（80文字まで）", text: $text, axis: .vertical)
                    .focused($isEditing)
                    .font(Theme.label(13))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1...3)
                    .padding(.horizontal, 13)
                    .padding(.vertical, 11)
                    .background(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(Theme.surfaceSoft)
                    )
                    .submitLabel(.done)

                HStack(spacing: 10) {
                    Text("\(HandoffMemo.cleaned(text).count) / 80")
                        .font(Theme.label(10))
                        .foregroundStyle(Theme.inkFaint)
                    Spacer(minLength: 0)
                    Button {
                        model.addMemo(text: text, template: template)
                        text = ""
                        isEditing = false
                    } label: {
                        Text("残す")
                            .font(Theme.label(13, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 96, height: 40)
                            .background(
                                Capsule(style: .continuous)
                                    .fill(canSubmit ? Theme.coral : Theme.coral.opacity(0.32))
                            )
                    }
                    .buttonStyle(.plain)
                    .disabled(!canSubmit)
                }
            }
        }
    }

    private func templateSymbol(_ item: MemoTemplate) -> String {
        switch item {
        case .milk: return "drop.fill"
        case .diaper: return "leaf.fill"
        case .medicine: return "pills.fill"
        case .mood: return "face.smiling"
        case .temperature: return "thermometer"
        case .other: return "square.and.pencil"
        }
    }

    private var canSubmit: Bool {
        !HandoffMemo.cleaned(text).isEmpty
    }

    // MARK: 一覧

    private var memoHeader: some View {
        HStack(spacing: 6) {
            SectionMark(text: "メモ", symbol: "list.bullet", tint: Theme.coral)
            Text("左にスワイプで削除")
                .font(Theme.label(9.5))
                .foregroundStyle(Theme.inkFaint)
                .lineLimit(1)
        }
    }

    @ViewBuilder
    private var memoRows: some View {
        let memos = Array(model.recentMemos.prefix(40))

        if memos.isEmpty {
            HStack(spacing: 9) {
                Badge(symbol: "pencil", tint: Theme.coral, size: 30)
                Text("まだありません。交代のときに、ひとこと残せます。")
                    .font(Theme.label(11.5))
                    .foregroundStyle(Theme.inkFaint)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Theme.surface)
            )
            .listRowInsets(rowInsets)
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
        } else {
            ForEach(memos) { memo in
                memoRow(memo)
                    .listRowInsets(rowInsets)
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                    .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                        Button(role: .destructive) {
                            model.deleteMemo(id: memo.id)
                        } label: {
                            Label("削除", systemImage: "trash")
                        }
                    }
            }
        }
    }

    private func memoRow(_ memo: HandoffMemo) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Badge(symbol: "person.fill", tint: Theme.parent(memo.author), size: 30)

            VStack(alignment: .leading, spacing: 3) {
                Text(memo.text)
                    .font(Theme.label(13, weight: .medium))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)

                HStack(spacing: 5) {
                    Text(model.settings.names.shortLabel(memo.author))
                        .foregroundStyle(Theme.parent(memo.author))
                    Text("・")
                    Text(memo.template.label)
                    Text("・")
                    Text(TimeText.stamp(memo.createdAt, now: Date()))
                    Spacer(minLength: 0)
                }
                .font(Theme.label(9.5))
                .foregroundStyle(Theme.inkFaint)
                .lineLimit(1)
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 13)
        .padding(.vertical, 11)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Theme.surface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(Theme.line, lineWidth: 1)
        )
        .contentShape(Rectangle())
        .contextMenu {
            Button(role: .destructive) {
                model.deleteMemo(id: memo.id)
            } label: {
                Label("削除", systemImage: "trash")
            }
        }
    }

    // MARK: 合図

    private var sosHeader: some View {
        SectionMark(text: "限界の合図", symbol: "hand.raised.fill", tint: Theme.alert)
    }

    @ViewBuilder
    private var sosRows: some View {
        let alerts = Array(model.records.sos.sorted { $0.createdAt > $1.createdAt }.prefix(6))

        if alerts.isEmpty {
            Text("まだありません")
                .font(Theme.label(11.5))
                .foregroundStyle(Theme.inkFaint)
                .padding(.horizontal, 4)
                .listRowInsets(rowInsets)
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
        } else {
            ForEach(alerts) { alert in
                HStack(alignment: .center, spacing: 9) {
                    Badge(symbol: "hand.raised.fill", tint: Theme.alert, size: 28)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("「\(alert.message)」")
                            .font(Theme.label(11.5))
                            .foregroundStyle(Theme.inkSoft)
                            .lineLimit(1)
                        Text("\(model.settings.names.shortLabel(alert.owner))・\(TimeText.stamp(alert.createdAt, now: Date()))")
                            .font(Theme.label(9.5))
                            .foregroundStyle(Theme.inkFaint)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 4)
                    Text(alert.isOpen ? "待ち" : "受け取った")
                        .font(Theme.label(10, weight: .bold))
                        .foregroundStyle(alert.isOpen ? Theme.alert : Theme.inkFaint)
                }
                .padding(.horizontal, 13)
                .padding(.vertical, 10)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(alert.isOpen ? Theme.alertSoft : Theme.surface)
                )
                .contentShape(Rectangle())
                .onTapGesture {
                    if alert.isOpen {
                        model.acknowledgeSOS(id: alert.id)
                    }
                }
                .listRowInsets(rowInsets)
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
            }
        }
    }
}
