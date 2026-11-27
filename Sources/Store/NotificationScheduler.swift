import Foundation
import UserNotifications
import YoruBatonCore

/// 交代の時刻を知らせる。
///
/// シフトは毎日同じなので、時刻だけを指定した繰り返しの通知を1本ずつ置く。
/// 呼び名やシフトを変えたときは、置き直す。
enum NotificationScheduler {
    private static let handoffPrefix = "handoff."
    private static let preNoticePrefix = "pre."
    private static let sosPrefix = "sos."

    static func requestAuthorization() async -> Bool {
        let center = UNUserNotificationCenter.current()
        do {
            return try await center.requestAuthorization(options: [.alert, .sound])
        } catch {
            return false
        }
    }

    static func reschedule(settings: AppSettings) {
        let center = UNUserNotificationCenter.current()
        Task {
            let pending = await center.pendingNotificationRequests()
            let ours = pending
                .map(\.identifier)
                .filter { $0.hasPrefix(handoffPrefix) || $0.hasPrefix(preNoticePrefix) }
            center.removePendingNotificationRequests(withIdentifiers: ours)

            guard settings.notificationsEnabled else { return }

            for segment in settings.schedule.singleOwnerSegments {
                let name = settings.names.name(segment.owner)

                let handoff = UNMutableNotificationContent()
                handoff.title = "交代の時間"
                handoff.body = "\(name)の番になりました"
                handoff.sound = .default
                var handoffDate = DateComponents()
                handoffDate.hour = (segment.startMinute / 60) % 24
                handoffDate.minute = segment.startMinute % 60
                try? await center.add(
                    UNNotificationRequest(
                        identifier: handoffPrefix + String(segment.startMinute),
                        content: handoff,
                        trigger: UNCalendarNotificationTrigger(dateMatching: handoffDate, repeats: true)
                    )
                )

                guard let offset = settings.preNoticeMinutes, offset > 0 else { continue }
                let pre = UNMutableNotificationContent()
                pre.title = "まもなく交代"
                pre.body = "\(offset)分後に\(name)の番です"
                pre.sound = .default
                let preMinute = ((segment.startMinute - offset) % 1440 + 1440) % 1440
                var preDate = DateComponents()
                preDate.hour = preMinute / 60
                preDate.minute = preMinute % 60
                try? await center.add(
                    UNNotificationRequest(
                        identifier: preNoticePrefix + String(segment.startMinute),
                        content: pre,
                        trigger: UNCalendarNotificationTrigger(dateMatching: preDate, repeats: true)
                    )
                )
            }
        }
    }

    /// パートナーから合図が届いたことを知らせる。
    static func postPartnerSOS(from owner: ShiftOwner, names: ParentNames) {
        let content = UNMutableNotificationContent()
        content.title = "交代の合図"
        content.body = "\(names.name(owner))から「限界なので代わってほしい」"
        content.sound = .default

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false)
        let center = UNUserNotificationCenter.current()
        Task {
            try? await center.add(
                UNNotificationRequest(
                    identifier: sosPrefix + UUID().uuidString,
                    content: content,
                    trigger: trigger
                )
            )
        }
    }

    static func cancelAll() {
        let center = UNUserNotificationCenter.current()
        Task {
            let pending = await center.pendingNotificationRequests()
            let ours = pending.map(\.identifier).filter {
                $0.hasPrefix(handoffPrefix) || $0.hasPrefix(preNoticePrefix)
            }
            center.removePendingNotificationRequests(withIdentifiers: ours)
        }
    }
}
