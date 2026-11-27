import SwiftUI

/// ウィジェットはアプリの Theme を読めないので、同じ色をここにも置く。
enum WidgetTheme {
    static let background = Color(hex: 0x0A0E15)
    static let ink = Color(hex: 0xE7EAF0)
    static let dim = Color(hex: 0xE7EAF0).opacity(0.52)
    static let faint = Color(hex: 0xE7EAF0).opacity(0.30)
    static let moon = Color(hex: 0x9DB4D4)
}

extension Color {
    init(hex: UInt32, alpha: Double = 1) {
        let red = Double((hex >> 16) & 0xFF) / 255.0
        let green = Double((hex >> 8) & 0xFF) / 255.0
        let blue = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: red, green: green, blue: blue, opacity: alpha)
    }
}
