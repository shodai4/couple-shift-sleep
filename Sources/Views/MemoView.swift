import SwiftUI
import YoruBatonCore

/// 交代のときに短く渡すメモと、限界の合図の履歴。
struct MemoView: View {
    @EnvironmentObject private var model: AppModel
    @State private var text = ""
    @State private var template: MemoTemplate = .milk
    @FocusState private var isEditing: Bool

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                composer
                memoList
                sosList
            }
            .padding(.horizontal, 18)
            .padding(.top, 14)
            .padding(.bottom, 28)
        }
        .background(Theme.night)
        .scrollIndicators(.hidden)
        .scrollDismissesKeyboard(.interactively)
    }

    // MARK: 書く

    private var composer: some View {
        Card(padding: 16) {
            VStack(alignment: .leading, spacing: 11) {
                HStack(spacing: 6) {
                    Text("引き継ぎメモ")
                        .font(Theme.heading(13))
                        .foregroundStyle(Theme.ink)
                    Spacer(minLength: 4)
                    Text("\(model.settings.names.name(model.mySide))として残す")
                        .font(Theme.label(10))
                        .foregroundStyle(Theme.inkFaint)
                        .lineLimit(1)
                }

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 7) {
                        ForEach(MemoTemplate.allCases, id: \.self) { item in
                            Chip(title: item.label, isSelected: template == item) {
                                template = item
                                text = item.prefix
                                isEditing = true
                            }
                        }
                    }
                    .padding(.vertical, 1)
                }

                TextField("ひとこと", text: $text, axis: .vertical)
                    .focused($isEditing)
                    .font(Theme.label(13))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1...3)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 10)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(Theme.surfaceHigh)
                    )
                    .submitLabel(.done)

                HStack(spacing: 10) {
                    Spacer(minLength: 0)
                    Button {
                        model.addMemo(text: text, template: template)
                        text = ""
                        isEditing = false
                    } label: {
                        Text("残す")
                            .font(Theme.label(12.5, weight: .medium))
                            .foregroundStyle(canSubmit ? Theme.ink : Theme.inkFaint)
                            .frame(width: 84, height: 36)
                            .background(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .fill(canSubmit ? Theme.surfaceHigh : Theme.surfaceHigh.opacity(0.5))
                            )
                    }
                    .buttonStyle(.plain)
                    .disabled(!canSubmit)
                }
            }
        }
    }

    private var canSubmit: Bool {
        !HandoffMemo.cleaned(text).isEmpty
    }

    // MARK: 一覧

    private var memoList: some View {
        VStack(alignment: .leading, spacing: 9) {
            SectionMark(text: "メモ")

            if model.recentMemos.isEmpty {
                Text("まだありません")
                    .font(Theme.label(12))
                    .foregroundStyle(Theme.inkFaint)
            } else {
                ForEach(model.recentMemos.prefix(40)) { memo in
                    memoRow(memo)
                }
            }
        }
    }

    private func memoRow(_ memo: HandoffMemo) -> some View {
        HStack(alignment: .top, spacing: 9) {
            Text(model.settings.names.shortLabel(memo.author))
                .font(Theme.label(9.5))
                .foregroundStyle(Theme.inkFaint)
                .frame(width: 32, alignment: .leading)
                .padding(.top, 2)

            VStack(alignment: .leading, spacing: 2) {
                Text(memo.text)
                    .font(Theme.label(12.5))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(2)
                Text("\(memo.template.label)　\(TimeText.stamp(memo.createdAt, now: Date()))")
                    .font(Theme.label(9.5))
                    .foregroundStyle(Theme.inkFaint)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 5)
        .contentShape(Rectangle())
        .contextMenu {
            Button(role: .destructive) {
                model.deleteMemo(id: memo.id)
            } label: {
                Text("削除")
            }
        }
    }

    // MARK: 合図

    private var sosList: some View {
        VStack(alignment: .leading, spacing: 9) {
            SectionMark(text: "限界の合図")

            let alerts = Array(model.records.sos.sorted { $0.createdAt > $1.createdAt }.prefix(6))

            if alerts.isEmpty {
                Text("まだありません")
                    .font(Theme.label(12))
                    .foregroundStyle(Theme.inkFaint)
            } else {
                ForEach(alerts) { alert in
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(model.settings.names.shortLabel(alert.owner))
                            .font(Theme.label(10))
                            .foregroundStyle(Theme.inkFaint)
                            .frame(width: 32, alignment: .leading)
                        Text("「\(alert.message)」")
                            .font(Theme.label(11.5))
                            .foregroundStyle(Theme.inkSoft)
                            .lineLimit(1)
                        Spacer(minLength: 4)
                        Text(alert.isOpen ? "待ち" : "受け取った")
                            .font(Theme.label(10))
                            .foregroundStyle(alert.isOpen ? Theme.alert : Theme.inkFaint)
                        Text(TimeText.stamp(alert.createdAt, now: Date()))
                            .font(Theme.label(9.5))
                            .foregroundStyle(Theme.inkFaint)
                    }
                    .padding(.vertical, 4)
                    .contentShape(Rectangle())
                    .onTapGesture {
                        if alert.isOpen {
                            model.acknowledgeSOS(id: alert.id)
                        }
                    }
                }
            }
        }
    }
}
