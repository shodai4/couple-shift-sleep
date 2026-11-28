import SwiftUI
import UIKit
import YoruBatonCore

// MARK: - 色

/// 夜に開いても刺さらず、昼に見ても温かい配色。
///
/// コーラルピンクを主役にして、パパとママは淡いブルーとピンクで見分ける。
/// ライトとダークの両方に合わせる。
enum Theme {
    /// 画面の下地。温かい白／やわらかいチャコール。
    static let bg = adaptive(0xFFF9F7, 0x1E1B1E)
    /// カードの下地。
    static let surface = adaptive(0xFFFFFF, 0x282428)
    /// ほんのり色づいた面（見出しの帯、入力欄の外側）。
    static let surfaceSoft = adaptive(0xFDF1EE, 0x322D33)
    /// 一段濃い面（入力欄、押せるもの）。
    static let surfaceHigh = adaptive(0xF8EAE6, 0x3A343B)
    /// 文字。
    static let ink = adaptive(0x3B3136, 0xF5EEF0)
    /// 補助の文字。
    static let inkSoft = adaptive(0x6E5F66, 0xCFC2C7)
    /// さらに薄い文字。
    static let inkFaint = adaptive(0x9C8C92, 0x9A8D93)
    /// 罫線。
    static let line = adaptive(0xEFE1DD, 0x3D373D)

    /// 主役のコーラルピンク。
    static let coral = adaptive(0xE87A88, 0xF28B96)
    /// 濃いめのコーラル。文字やアイコンに。
    static let coralDeep = adaptive(0xD4616F, 0xF7A6AE)
    /// コーラルの淡い面。
    static let coralSoft = adaptive(0xFDE7EA, 0x3F2C31)

    /// パパの淡いブルー。
    static let blue = adaptive(0x7FA8D9, 0x9CBEE6)
    static let blueSoft = adaptive(0xE9F1FB, 0x2B3443)

    /// ママの淡いピンク（コーラルと同じ系統）。
    static let pink = adaptive(0xE87A88, 0xF28B96)
    static let pinkSoft = adaptive(0xFDE7EA, 0x3F2C31)

    /// おむつや「ふたりで」のミント。
    static let mint = adaptive(0x7FC3AC, 0x9FD9C6)
    static let mintSoft = adaptive(0xE5F6F0, 0x263A33)

    /// 睡眠の淡いラベンダー。
    static let sleep = adaptive(0x9E90CC, 0xB6A9E2)
    static let sleepSoft = adaptive(0xEFEBFA, 0x302C40)

    /// 注意のやわらかい黄色。
    static let butter = adaptive(0xD9A94F, 0xEBC97F)
    static let butterSoft = adaptive(0xFBF1D9, 0x3B3427)

    /// 限界の合図。原色にしない。
    static let alert = adaptive(0xD9636E, 0xE8888F)
    static let alertSoft = adaptive(0xFBE3E4, 0x3D2B2D)

    /// カードの影。ライトのときだけ、ごく薄く。
    static let shadow = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor.clear
            : UIColor(red: 0.45, green: 0.24, blue: 0.26, alpha: 0.07)
    })

    /// パパ・ママ・ふたりの色。
    static func parent(_ owner: ShiftOwner) -> Color {
        switch owner {
        case .first: return blue
        case .second: return pink
        case .both: return mint
        }
    }

    static func parentSoft(_ owner: ShiftOwner) -> Color {
        switch owner {
        case .first: return blueSoft
        case .second: return pinkSoft
        case .both: return mintSoft
        }
    }

    /// カードの地に使う、うっすら色づいたグラデーション。
    static func warmGradient(_ tint: Color = Theme.coral) -> LinearGradient {
        LinearGradient(
            colors: [tint.opacity(0.16), Theme.surface],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    // MARK: 文字

    /// 説明の文字。
    static func label(_ size: CGFloat = 12, weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight, design: .rounded)
    }

    /// 数字。等幅で桁が揺れない。
    static func number(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight, design: .rounded).monospacedDigit()
    }

    /// 見出し。丸みのある書体で、やわらかく。
    static func heading(_ size: CGFloat = 15, weight: Font.Weight = .semibold) -> Font {
        .system(size: size, weight: weight, design: .rounded)
    }

    /// いちばん大きい見出し。
    static func title(_ size: CGFloat = 24, weight: Font.Weight = .bold) -> Font {
        .system(size: size, weight: weight, design: .rounded)
    }

    // MARK: 内部

    private static func uiColor(_ hex: UInt32) -> UIColor {
        UIColor(
            red: CGFloat((hex >> 16) & 0xFF) / 255.0,
            green: CGFloat((hex >> 8) & 0xFF) / 255.0,
            blue: CGFloat(hex & 0xFF) / 255.0,
            alpha: 1
        )
    }

    static func adaptive(_ light: UInt32, _ dark: UInt32) -> Color {
        Color(UIColor { traits in
            Theme.uiColor(traits.userInterfaceStyle == .dark ? dark : light)
        })
    }
}

extension Color {
    init(hex: UInt32, alpha: Double = 1) {
        let red = Double((hex >> 16) & 0xFF) / 255.0
        let green = Double((hex >> 8) & 0xFF) / 255.0
        let blue = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: red, green: green, blue: blue, opacity: alpha)
    }
}

// MARK: - 面と線

/// 高さ1ptの罫線。
struct Hairline: View {
    var color: Color = Theme.line

    var body: some View {
        Rectangle()
            .fill(color)
            .frame(height: 1)
    }
}

/// 節の見出し。小さな丸いアイコンと文字。
struct SectionMark: View {
    let text: String
    var symbol: String? = nil
    var tint: Color = Theme.coral

    var body: some View {
        HStack(spacing: 7) {
            if let symbol {
                Image(systemName: symbol)
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(tint)
                    .frame(width: 20, height: 20)
                    .background(Circle().fill(tint.opacity(0.14)))
            }
            Text(text)
                .font(Theme.label(12, weight: .semibold))
                .foregroundStyle(Theme.inkSoft)
            Spacer(minLength: 4)
        }
        .padding(.leading, 2)
    }
}

/// 角の丸い面。ライトでは影をうっすら落とす。
struct Card<Content: View>: View {
    var padding: CGFloat
    var corner: CGFloat
    var tint: Color?
    var content: Content

    init(padding: CGFloat = 18, corner: CGFloat = 22, tint: Color? = nil, @ViewBuilder content: () -> Content) {
        self.padding = padding
        self.corner = corner
        self.tint = tint
        self.content = content()
    }

    private var backgroundStyle: AnyShapeStyle {
        if let tint {
            return AnyShapeStyle(Theme.warmGradient(tint))
        }
        return AnyShapeStyle(Theme.surface)
    }

    var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: corner, style: .continuous)
                    .fill(backgroundStyle)
            )
            .overlay(
                RoundedRectangle(cornerRadius: corner, style: .continuous)
                    .strokeBorder(Theme.line, lineWidth: 1)
            )
            .shadow(color: Theme.shadow, radius: 14, x: 0, y: 6)
    }
}

/// 丸いアイコン。記録の種類を見分ける。
struct Badge: View {
    let symbol: String
    var tint: Color = Theme.coral
    var background: Color? = nil
    var size: CGFloat = 38

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: size * 0.44, weight: .semibold))
            .foregroundStyle(tint)
            .frame(width: size, height: size)
            .background(Circle().fill(background ?? tint.opacity(0.15)))
    }
}

// MARK: - 押せるもの

/// 画面の主な操作。コーラルで塗る。
struct PrimaryButton: View {
    let title: String
    var symbol: String? = nil
    var tint: Color = .white
    var background: Color = Theme.coral
    var height: CGFloat = 50
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 7) {
                if let symbol {
                    Image(systemName: symbol)
                        .font(.system(size: 14, weight: .semibold))
                }
                Text(title)
                    .font(Theme.label(14.5, weight: .bold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .foregroundStyle(tint)
            .frame(maxWidth: .infinity)
            .frame(height: height)
            .background(
                Capsule(style: .continuous).fill(background)
            )
            .shadow(color: background.opacity(0.25), radius: 10, x: 0, y: 4)
        }
        .buttonStyle(.plain)
    }
}

/// 控えめな操作。淡い色の面で示す。
struct ActionButton: View {
    let title: String
    var symbol: String? = nil
    var tint: Color = Theme.coralDeep
    var background: Color = Theme.coralSoft
    var height: CGFloat = 48
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let symbol {
                    Image(systemName: symbol)
                        .font(.system(size: 13, weight: .semibold))
                }
                Text(title)
                    .font(Theme.label(13, weight: .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            .foregroundStyle(tint)
            .frame(maxWidth: .infinity)
            .frame(height: height)
            .background(Capsule(style: .continuous).fill(background))
        }
        .buttonStyle(.plain)
    }
}

/// 文字だけの控えめな操作。
struct QuietButton: View {
    let title: String
    var symbol: String? = nil
    var tint: Color = Theme.coralDeep
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 4) {
                if let symbol {
                    Image(systemName: symbol)
                        .font(.system(size: 11, weight: .semibold))
                }
                Text(title)
                    .font(Theme.label(12, weight: .semibold))
                    .lineLimit(1)
            }
            .foregroundStyle(tint)
            .padding(.vertical, 6)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// 項目を選ぶ小さな札。
struct Chip: View {
    let title: String
    var isSelected: Bool
    var symbol: String? = nil
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 4) {
                if let symbol {
                    Image(systemName: symbol)
                        .font(.system(size: 10, weight: .semibold))
                }
                Text(title)
                    .font(Theme.label(12, weight: isSelected ? .bold : .regular))
                    .lineLimit(1)
            }
            .foregroundStyle(isSelected ? Theme.coralDeep : Theme.inkSoft)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(
                Capsule(style: .continuous)
                    .fill(isSelected ? Theme.coralSoft : Theme.surfaceSoft)
            )
            .overlay(
                Capsule(style: .continuous)
                    .strokeBorder(isSelected ? Theme.coral.opacity(0.45) : Color.clear, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 棒

/// 細い棒。値は 0...1。
struct ThinBar: View {
    let value: Double
    var tint: Color = Theme.coral
    var height: CGFloat = 6

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.surfaceHigh)
                Capsule()
                    .fill(tint)
                    .frame(width: max(0, min(1, value)) * geometry.size.width)
            }
        }
        .frame(height: height)
    }
}

/// ふたりの割合を1本で見せる棒。
struct SplitBar: View {
    /// 先の人の割合（0...1）。
    let firstShare: Double
    var firstTint: Color = Theme.blue
    var secondTint: Color = Theme.pink
    var height: CGFloat = 10

    var body: some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            let share = max(0, min(1, firstShare))
            HStack(spacing: 3) {
                Capsule()
                    .fill(firstTint)
                    .frame(width: max(0, width * share - 1.5))
                Capsule()
                    .fill(secondTint)
                    .frame(width: max(0, width * (1 - share) - 1.5))
            }
        }
        .frame(height: height)
    }
}
