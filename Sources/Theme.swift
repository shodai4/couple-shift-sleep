import SwiftUI

// MARK: - 色

/// 深夜に開いても目に刺さらない、藍と月光の落ち着いた配色。
enum Theme {
    /// 画面の下地。いちばん暗い藍。
    static let night = Color(hex: 0x0A0E15)
    /// カードの下地。
    static let surface = Color(hex: 0x121825)
    /// 一段明るい面（押せるもの、入力欄）。
    static let surfaceHigh = Color(hex: 0x17202F)
    /// 文字。真白ではなく、少し青みを落とした白。
    static let ink = Color(hex: 0xE7EAF0)
    /// 補助の文字。
    static let inkSoft = Color(hex: 0xE7EAF0).opacity(0.60)
    /// さらに薄い文字。見出しや単位。
    static let inkFaint = Color(hex: 0xE7EAF0).opacity(0.36)
    /// 罫線。
    static let line = Color.white.opacity(0.07)
    /// 月光。当番と交代の合図にだけ使う。
    static let moon = Color(hex: 0x9DB4D4)
    /// 休息と睡眠。
    static let warm = Color(hex: 0xC7AD86)
    /// 限界の合図。くすんだ赤。原色にしない。
    static let alert = Color(hex: 0xB77A70)

    /// 説明の文字。
    static func label(_ size: CGFloat = 12, weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight)
    }

    /// 数字。等幅で桁が揺れない。
    static func number(_ size: CGFloat, weight: Font.Weight = .light) -> Font {
        .system(size: size, weight: weight, design: .rounded).monospacedDigit()
    }

    /// 見出し。字間を少し開ける。
    static func heading(_ size: CGFloat = 15, weight: Font.Weight = .medium) -> Font {
        .system(size: size, weight: weight)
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

/// 高さ1ptの罫線。影ではなく線で区切る。
struct Hairline: View {
    var color: Color = Theme.line

    var body: some View {
        Rectangle()
            .fill(color)
            .frame(height: 1)
    }
}

/// 節の見出し。小さな文字と罫線。
struct SectionMark: View {
    let text: String

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(text)
                .font(Theme.label(11, weight: .medium))
                .foregroundStyle(Theme.inkFaint)
                .tracking(0.6)
            Hairline()
        }
    }
}

/// 角の丸い面。
struct Card<Content: View>: View {
    var padding: CGFloat
    var content: Content

    init(padding: CGFloat = 16, @ViewBuilder content: () -> Content) {
        self.padding = padding
        self.content = content()
    }

    var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Theme.surface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(Theme.line, lineWidth: 1)
            )
    }
}

// MARK: - 押せるもの

/// 画面の主な操作。原色で塗らず、面の明るさで示す。
struct ActionButton: View {
    let title: String
    var tint: Color = Theme.ink
    var background: Color = Theme.surfaceHigh
    var height: CGFloat = 46
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(Theme.label(14, weight: .medium))
                .foregroundStyle(tint)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity)
                .frame(height: height)
                .background(
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .fill(background)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .strokeBorder(Theme.line, lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
    }
}

/// 文字だけの控えめな操作。
struct QuietButton: View {
    let title: String
    var tint: Color = Theme.inkSoft
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(Theme.label(12.5))
                .foregroundStyle(tint)
                .lineLimit(1)
                .padding(.vertical, 6)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// 項目を選ぶ小さな札。
struct Chip: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(Theme.label(12.5, weight: isSelected ? .medium : .regular))
                .foregroundStyle(isSelected ? Theme.ink : Theme.inkSoft)
                .lineLimit(1)
                .padding(.horizontal, 11)
                .padding(.vertical, 7)
                .background(
                    Capsule().fill(isSelected ? Theme.surfaceHigh : Color.clear)
                )
                .overlay(
                    Capsule().strokeBorder(isSelected ? Theme.line : Theme.line.opacity(0.6), lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 棒

/// 細い棒。値は 0...1。
struct ThinBar: View {
    let value: Double
    var tint: Color = Theme.moon
    var height: CGFloat = 3

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.line)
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
    var firstTint: Color = Theme.moon
    var secondTint: Color = Theme.warm
    var height: CGFloat = 6

    var body: some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            let share = max(0, min(1, firstShare))
            HStack(spacing: 2) {
                Capsule()
                    .fill(firstTint)
                    .frame(width: max(0, width * share - 1))
                Capsule()
                    .fill(secondTint)
                    .frame(width: max(0, width * (1 - share) - 1))
            }
        }
        .frame(height: height)
    }
}
