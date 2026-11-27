import Foundation
import XCTest
@testable import YoruBatonCore

/// 試験のための固定の暦。夏時間のない日本時間で、日付をそのまま組み立てる。
func tokyoCalendar() -> Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Asia/Tokyo") ?? TimeZone(secondsFromGMT: 9 * 3600)!
    calendar.locale = Locale(identifier: "ja_JP")
    return calendar
}

func makeDate(
    _ year: Int,
    _ month: Int,
    _ day: Int,
    _ hour: Int = 0,
    _ minute: Int = 0,
    calendar: Calendar
) -> Date {
    var components = DateComponents()
    components.year = year
    components.month = month
    components.day = day
    components.hour = hour
    components.minute = minute
    components.second = 0
    guard let date = calendar.date(from: components) else {
        fatalError("日付を組み立てられません: \(year)-\(month)-\(day) \(hour):\(minute)")
    }
    return date
}

extension XCTestCase {
    var calendar: Calendar { tokyoCalendar() }

    func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 0, _ minute: Int = 0) -> Date {
        makeDate(year, month, day, hour, minute, calendar: calendar)
    }
}
