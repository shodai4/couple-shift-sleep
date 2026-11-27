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
                VStack(alignment: .leading, spacing: 18) {
                    if let code = model.pairCode {
                        paired(code: code)
                    } else {
                        unpaired
                    }
                }
                .padding(.horizontal, 18)
                .padding(.top, 14)
                .padding(.bottom, 28)
            }
            .background(Theme.night)
            .scrollIndicators(.hidden)
            .navigationTitle("つながり")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("閉じる") { dismiss() }
                        .foregroundStyle(Theme.inkSoft)
                }
            }
            .toolbarBackground(Theme.night, for: .navigationBar)
        }
        .preferredColorScheme(.dark)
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
        VStack(alignment: .leading, spacing: 16) {
            Text("片方の端末でコードを作り、もう片方で入れます。会員登録はありません。")
                .font(Theme.label(12))
                .foregroundStyle(Theme.inkSoft)
                .fixedSize(horizontal: false, vertical: true)

            Card(padding: 16) {
                VStack(alignment: .leading, spacing: 11) {
                    Text("コードを作る")
                        .font(Theme.label(11, weight: .medium))
                        .foregroundStyle(Theme.inkFaint)
                        .tracking(0.5)
                    Text("この端末の当番と記録を、コードを知っている端末とだけ分け合います。")
                        .font(Theme.label(11))
                        .foregroundStyle(Theme.inkSoft)
                        .fixedSize(horizontal: false, vertical: true)
                    ActionButton(title: "6桁のコードを作る") {
                        model.createPairCode()
                    }
                }
            }

            Card(padding: 16) {
                VStack(alignment: .leading, spacing: 11) {
                    Text("コードを入れる")
                        .font(Theme.label(11, weight: .medium))
                        .foregroundStyle(Theme.inkFaint)
                        .tracking(0.5)
                    TextField("123456", text: $input)
                        .focused($isEditing)
                        .keyboardType(.numberPad)
                        .font(Theme.number(22, weight: .medium))
                        .foregroundStyle(Theme.ink)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .background(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(Theme.surfaceHigh)
                        )
                        .onChange(of: input) { _, newValue in
                            let digits = PairCode.normalize(newValue)
                            if digits != newValue {
                                input = digits
                            }
                        }
                    ActionButton(
                        title: "つなぐ",
                        tint: PairCode.isValid(input) ? Theme.ink : Theme.inkFaint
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
        VStack(alignment: .leading, spacing: 16) {
            Card(padding: 18) {
                VStack(alignment: .leading, spacing: 12) {
                    Text("ふたりのコード")
                        .font(Theme.label(11, weight: .medium))
                        .foregroundStyle(Theme.inkFaint)
                        .tracking(0.5)

                    Text(PairCode.formatted(code))
                        .font(Theme.number(30, weight: .light))
                        .foregroundStyle(Theme.ink)
                        .tracking(2)

                    HStack(spacing: 14) {
                        QuietButton(title: "コードを写す", tint: Theme.moon) {
                            model.copyPairCode()
                        }
                        QuietButton(title: "いま同期", tint: Theme.inkSoft) {
                            model.syncNow()
                        }
                        Spacer(minLength: 0)
                    }
                }
            }

            HStack(spacing: 6) {
                Circle()
                    .fill(model.syncStatus == .waiting ? Theme.warm : Theme.moon)
                    .frame(width: 5, height: 5)
                Text(model.syncLabel)
                    .font(Theme.label(11))
                    .foregroundStyle(Theme.inkSoft)
                Spacer(minLength: 4)
                if let last = model.lastSyncedAt {
                    Text(TimeText.ago(last, now: Date()))
                        .font(Theme.label(10.5))
                        .foregroundStyle(Theme.inkFaint)
                }
            }

            Text("アプリを開いている間、20秒ごとに分け合います。相手の端末が閉じているときは、次に開いたときに届きます。")
                .font(Theme.label(10.5))
                .foregroundStyle(Theme.inkFaint)
                .fixedSize(horizontal: false, vertical: true)

            Hairline()

            QuietButton(title: "つながりをやめる", tint: Theme.alert) {
                showUnpairConfirm = true
            }
        }
    }
}
