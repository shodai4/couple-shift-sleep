import SwiftUI
import YoruBatonCore

/// 6桁のコードで2台をつなぐ。会員登録はない。
struct PairingView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss

    @State private var input = ""
    @State private var showUnpairConfirm = false
    @FocusState private var isEditing: Bool

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if let code = model.pairCode {
                        paired(code: code)
                    } else {
                        unpaired
                    }
                }
                .padding(.horizontal, 18)
                .padding(.top, 12)
                .padding(.bottom, 24)
            }
            .background(Theme.bg)
            .scrollIndicators(.hidden)
            .navigationTitle("つながり")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("閉じる") { dismiss() }
                        .foregroundStyle(Theme.inkSoft)
                }
            }
            .toolbarBackground(Theme.bg, for: .navigationBar)
        }
        .confirmationDialog("つながりをやめますか", isPresented: $showUnpairConfirm, titleVisibility: .visible) {
            Button("やめる", role: .destructive) {
                model.unpair()
                dismiss()
            }
            Button("戻る", role: .cancel) {}
        } message: {
            Text("この端末の記録は残ります。ふたりで分け合っていたデータは消えます。")
        }
    }

    // MARK: つながっていない

    private var unpaired: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                Badge(symbol: "link", tint: Theme.mint, size: 36)
                Text("片方の端末でコードを作り、もう片方で入れます。会員登録はありません。")
                    .font(Theme.label(11.5))
                    .foregroundStyle(Theme.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Card(padding: 16, tint: Theme.coral) {
                VStack(alignment: .leading, spacing: 11) {
                    Text("コードを作る")
                        .font(Theme.heading(13))
                        .foregroundStyle(Theme.ink)
                    Text("この端末の当番と記録を、コードを知っている端末とだけ分け合います。")
                        .font(Theme.label(11))
                        .foregroundStyle(Theme.inkSoft)
                        .fixedSize(horizontal: false, vertical: true)
                    PrimaryButton(title: "6桁のコードを作る", symbol: "number", height: 46) {
                        model.createPairCode()
                    }
                }
            }

            Card(padding: 16, tint: Theme.blue) {
                VStack(alignment: .leading, spacing: 11) {
                    Text("コードを入れる")
                        .font(Theme.heading(13))
                        .foregroundStyle(Theme.ink)
                    TextField("123456", text: $input)
                        .focused($isEditing)
                        .keyboardType(.numberPad)
                        .font(Theme.number(24, weight: .bold))
                        .foregroundStyle(Theme.ink)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 11)
                        .background(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(Theme.surfaceSoft)
                        )
                        .onChange(of: input) { _, newValue in
                            let digits = PairCode.normalize(newValue)
                            if digits != newValue {
                                input = digits
                            }
                        }
                    PrimaryButton(
                        title: "つなぐ",
                        symbol: "link",
                        background: PairCode.isValid(input) ? Theme.coral : Theme.coral.opacity(0.35),
                        height: 46
                    ) {
                        model.joinPair(code: input)
                        input = ""
                        isEditing = false
                    }
                    .disabled(!PairCode.isValid(input))
                }
            }
        }
    }

    // MARK: つながっている

    private func paired(code: String) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Card(padding: 18, tint: Theme.mint) {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 7) {
                        Badge(symbol: "checkmark.seal.fill", tint: Theme.mint, size: 26)
                        Text("ふたりのコード")
                            .font(Theme.label(11, weight: .bold))
                            .foregroundStyle(Theme.inkFaint)
                    }

                    Text(PairCode.formatted(code))
                        .font(Theme.number(32, weight: .bold))
                        .foregroundStyle(Theme.ink)
                        .tracking(3)

                    HStack(spacing: 14) {
                        QuietButton(title: "コードを写す", symbol: "doc.on.doc", tint: Theme.coralDeep) {
                            model.copyPairCode()
                        }
                        QuietButton(title: "いま同期", symbol: "arrow.clockwise", tint: Theme.inkSoft) {
                            model.syncNow()
                        }
                        Spacer(minLength: 0)
                    }
                }
            }

            Card(padding: 13) {
                HStack(spacing: 6) {
                    Circle()
                        .fill(model.syncStatus == .waiting ? Theme.butter : Theme.mint)
                        .frame(width: 7, height: 7)
                    Text(model.syncLabel)
                        .font(Theme.label(11, weight: .semibold))
                        .foregroundStyle(Theme.inkSoft)
                    Spacer(minLength: 4)
                    if let last = model.lastSyncedAt {
                        Text(TimeText.ago(last, now: Date()))
                            .font(Theme.label(10))
                            .foregroundStyle(Theme.inkFaint)
                    }
                }
            }

            Text("アプリを開いている間、20秒ごとに分け合います。相手の端末が閉じているときは、次に開いたときに届きます。")
                .font(Theme.label(10.5))
                .foregroundStyle(Theme.inkFaint)
                .fixedSize(horizontal: false, vertical: true)

            Hairline()

            QuietButton(title: "つながりをやめる", symbol: "xmark.circle", tint: Theme.alert) {
                showUnpairConfirm = true
            }
        }
    }
}
