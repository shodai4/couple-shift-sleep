import Foundation

/// 画面とウィジェットで同じ言い方にするための、文字の組み立て。
///
/// 数字の桁や単位の位置が画面ごとにずれないよう、ここだけで決める。
public enum TimeText {
    /// 「5時間」「1時間30分」「45分」「0分」
    public static func minutesLabel(_ minutes: Int) -> String {
        let total = max(0, minutes)
        let hours = total / 60
        let rest = total % 60
        if hours == 0 {
            return "\(rest)分"
        }
        if rest == 0 {
            return "\(hours)時間"
        }
        return "\(hours)時間\(rest)分"
    }

    /// 交代までの残り。「2時間14分」「14分」「まもなく」
    public static func countdown(_ seconds: Int) -> String {
        if seconds <= 30 {
            return "まもなく"
        }
        let minutes = Int((Double(seconds) / 60).rounded(.up))
        if minutes >= 60 {
            let hours = minutes / 60
            let rest = minutes % 60
            if rest == 0 {
                return "\(hours)時間"
            }
            return "\(hours)時間\(rest)分"
        }
        return "\(minutes)分"
    }

    /// 時計の表示。「02:00」
    public static func clock(minuteOfDay: Int) -> String {
        let value = ((minuteOfDay % 1440) + 1440) % 1440
        return String(format: "%02d:%02d", value / 60, value % 60)
    }

    /// 時計の表示。「02:00」
    public static func clock(_ date: Date, calendar: Calendar = .current) -> String {
        let components = calendar.dateComponents([.hour, .minute], from: date)
        return clock(minuteOfDay: (components.hour ?? 0) * 60 + (components.minute ?? 0))
    }

    /// 短い残り時間。「2:14」「4:02:10」のような数字だけの形（ウィジェット用）。
    public static func digits(_ seconds: Int) -> String {
        let total = max(0, seconds)
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        if hours > 0 {
            return String(format: "%d:%02d", hours, minutes)
        }
        return String(format: "%d:%02d", minutes, total % 60)
    }

    /// 「11月28日（金）」
    public static func dayLabel(_ date: Date, calendar: Calendar = .current) -> String {
        let components = calendar.dateComponents([.month, .day, .weekday], from: date)
        let month = components.month ?? 1
        let day = components.day ?? 1
        return "\(month)月\(day)日（\(weekdaySymbol(components.weekday))）"
    }

    /// 「28日」
    public static func shortDay(_ date: Date, calendar: Calendar = .current) -> String {
        let components = calendar.dateComponents([.day], from: date)
        return "\(components.day ?? 1)日"
    }

    /// 「昨日」「今日」「11月27日」
    public static func relativeDay(_ date: Date, now: Date, calendar: Calendar = .current) -> String {
        if calendar.isDate(date, inSameDayAs: now) {
            return "今日"
        }
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: now),
           calendar.isDate(date, inSameDayAs: yesterday) {
            return "昨日"
        }
        return dayLabel(date, calendar: calendar)
    }

    /// メモや記録の時刻。「02:45」「昨日 23:10」「11月26日 21:00」
    public static func stamp(_ date: Date, now: Date, calendar: Calendar = .current) -> String {
        if calendar.isDate(date, inSameDayAs: now) {
            return clock(date, calendar: calendar)
        }
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: now),
           calendar.isDate(date, inSameDayAs: yesterday) {
            return "昨日 \(clock(date, calendar: calendar))"
        }
        let components = calendar.dateComponents([.month, .day], from: date)
        return "\(components.month ?? 1)月\(components.day ?? 1)日 \(clock(date, calendar: calendar))"
    }

    /// 「たったいま」「23分前」「2時間前」「昨日」
    public static func ago(_ date: Date, now: Date, calendar: Calendar = .current) -> String {
        let seconds = now.timeIntervalSince(date)
        if seconds < 60 {
            return "たったいま"
        }
        if seconds < 3600 {
            return "\(Int(seconds / 60))分前"
        }
        if calendar.isDate(date, inSameDayAs: now) {
            return "\(Int(seconds / 3600))時間前"
        }
        return relativeDay(date, now: now, calendar: calendar)
    }

    /// 曜日。Calendar の weekday（1 = 日曜）から。
    public static func weekdaySymbol(_ weekday: Int?) -> String {
        switch weekday ?? 0 {
        case 1: return "日"
        case 2: return "月"
        case 3: return "火"
        case 4: return "水"
        case 5: return "木"
        case 6: return "金"
        case 7: return "土"
        default: return ""
        }
    }

    /// 名簿の1行。「パパ 5時間（21:00〜02:00）」
    public static func segmentLine(start: Date, end: Date, calendar: Calendar = .current) -> String {
        "\(clock(start, calendar: calendar))〜\(clock(end, calendar: calendar))"
    }
}
