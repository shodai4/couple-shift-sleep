import SwiftUI

/// ウィジェットはアプリの Theme を読めないので、同じ色をここにも置く。
enum WidgetTheme {
    static let background = Color(hex: 0x231F23)
    static let ink = Color(hex: 0xF7F0F0)
    static let dim = Color(hex: 0xF7F0F0).opacity(0.62)
    static let faint = Color(hex: 0xF7F0F0).opacity(0.36)
    /// コーラルピンク。当番と交代の合図にだけ使う。
    static let moon = Color(hex: 0xF28B96)
}

extension Color {
    init(hex: UInt32, alpha: Double = 1) {
        let red = Double((hex >> 16) & 0xFF) / 255.0
        let green = Double((hex >> 8) & 0xFF) / 255.0
        let blue = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: red, green: green, blue: blue, opacity: alpha)
    }
}
