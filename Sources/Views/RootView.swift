import Combine
import SwiftUI
import YoruBatonCore

extension Notification.Name {
    /// 引き継ぎタブへ移る。
    static let yoruOpenMemo = Notification.Name("yoru.open.memo")
    /// 設定タブへ移る。
    static let yoruOpenSettings = Notification.Name("yoru.open.settings")
}

/// 下部の4つで切り替える。片手で届く位置に、丸いタブを置く。
struct RootView: View {
    @EnvironmentObject private var model: AppModel
    @State private var selection: Tab = .tonight
    @State private var showOnboarding = false

    enum Tab: Hashable, CaseIterable {
        case tonight
        case record
        case memo
        case settings

        var title: String {
            switch self {
            case .tonight: return "今夜"
            case .record: return "記録"
            case .memo: return "引き継ぎ"
            case .settings: return "設定"
            }
        }

        var symbol: String {
            switch self {
            case .tonight: return "moon"
            case .record: return "chart.bar"
            case .memo: return "text.bubble"
            case .settings: return "gearshape"
            }
        }

        var selectedSymbol: String {
            switch self {
            case .tonight: return "moon.stars.fill"
            case .record: return "chart.bar.fill"
            case .memo: return "text.bubble.fill"
            case .settings: return "gearshape.fill"
            }
        }
    }

    var body: some View {
        ZStack(alignment: .top) {
            TabView(selection: $selection) {
                TonightView()
                    .toolbar(.hidden, for: .tabBar)
                    .tag(Tab.tonight)

                RecordView()
                    .toolbar(.hidden, for: .tabBar)
                    .tag(Tab.record)

                MemoView()
                    .toolbar(.hidden, for: .tabBar)
                    .tag(Tab.memo)

                SettingsView()
                    .toolbar(.hidden, for: .tabBar)
                    .tag(Tab.settings)
            }
            .tint(Theme.coral)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                tabBar
            }

            if let notice = model.notice {
                noticeBanner(notice)
                    .padding(.horizontal, 18)
                    .padding(.top, 8)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .background(Theme.bg.ignoresSafeArea())
        .animation(.easeOut(duration: 0.18), value: model.notice)
        .onOpenURL { _ in selection = .tonight }
        .onReceive(NotificationCenter.default.publisher(for: .yoruOpenMemo)) { _ in
            selection = .memo
        }
        .onReceive(NotificationCenter.default.publisher(for: .yoruOpenSettings)) { _ in
            selection = .settings
        }
        .onAppear {
            showOnboarding = model.needsOnboarding
        }
        .fullScreenCover(isPresented: $showOnboarding) {
            OnboardingView()
                .environmentObject(model)
        }
    }

    // MARK: タブ

    private var tabBar: some View {
        HStack(spacing: 4) {
            ForEach(Tab.allCases, id: \.self) { tab in
                Button {
                    selection = tab
                } label: {
                    VStack(spacing: 3) {
                        Image(systemName: selection == tab ? tab.selectedSymbol : tab.symbol)
                            .font(.system(size: 18, weight: .semibold))
                        Text(tab.title)
                            .font(Theme.label(10, weight: .bold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .foregroundStyle(selection == tab ? Theme.coralDeep : Theme.inkFaint)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 7)
                    .background(
                        Capsule(style: .continuous)
                            .fill(selection == tab ? Theme.coralSoft : Color.clear)
                    )
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 7)
        .background(
            Capsule(style: .continuous)
                .fill(Theme.surface)
                .shadow(color: Theme.shadow, radius: 14, x: 0, y: 5)
        )
        .overlay(
            Capsule(style: .continuous)
                .strokeBorder(Theme.line, lineWidth: 1)
        )
        .padding(.horizontal, 14)
        .padding(.bottom, 4)
    }

    // MARK: お知らせ

    private func noticeBanner(_ text: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(Theme.coral)
            Text(text)
                .font(Theme.label(12, weight: .semibold))
                .foregroundStyle(Theme.ink)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .background(
            Capsule(style: .continuous)
                .fill(Theme.surface)
                .shadow(color: Theme.shadow, radius: 10, x: 0, y: 4)
        )
        .overlay(
            Capsule(style: .continuous)
                .strokeBorder(Theme.coral.opacity(0.28), lineWidth: 1)
        )
        .onTapGesture {
            model.notice = nil
        }
    }
}
