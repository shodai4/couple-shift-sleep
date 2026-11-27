import SwiftUI
import YoruBatonCore

/// 下部の4つで切り替える。片手で届く位置に置く。
struct RootView: View {
    @EnvironmentObject private var model: AppModel
    @State private var selection: Tab = .tonight

    enum Tab: Hashable {
        case tonight
        case record
        case memo
        case settings
    }

    var body: some View {
        ZStack(alignment: .top) {
            TabView(selection: $selection) {
                TonightView()
                    .tabItem { Label("今夜", systemImage: "moon") }
                    .tag(Tab.tonight)

                RecordView()
                    .tabItem { Label("記録", systemImage: "chart.bar") }
                    .tag(Tab.record)

                MemoView()
                    .tabItem { Label("引き継ぎ", systemImage: "text.alignleft") }
                    .tag(Tab.memo)

                SettingsView()
                    .tabItem { Label("設定", systemImage: "slider.horizontal.3") }
                    .tag(Tab.settings)
            }
            .tint(Theme.moon)
            .toolbarBackground(Theme.surface, for: .tabBar)
            .toolbarBackground(.visible, for: .tabBar)
            .toolbarColorScheme(.dark, for: .tabBar)

            if let notice = model.notice {
                noticeBanner(notice)
                    .padding(.horizontal, 18)
                    .padding(.top, 8)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .animation(.easeOut(duration: 0.18), value: model.notice)
        .background(Theme.night)
        .onOpenURL { _ in selection = .tonight }
    }

    private func noticeBanner(_ text: String) -> some View {
        HStack(spacing: 8) {
            Text(text)
                .font(Theme.label(11.5))
                .foregroundStyle(Theme.ink)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(Theme.surfaceHigh)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .strokeBorder(Theme.line, lineWidth: 1)
        )
        .onTapGesture {
            model.notice = nil
        }
    }
}
