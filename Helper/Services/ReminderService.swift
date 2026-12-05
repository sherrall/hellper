import Foundation
import UserNotifications

/// 复评提醒调度：每周（周一）/ 每月（1 号）在指定时刻重复提醒。
@MainActor
enum ReminderService {
    enum Frequency: String, CaseIterable, Identifiable {
        case weekly
        case monthly

        var id: String { rawValue }

        /// 本地化标签（经 L10n，key 为英文原文）。
        @MainActor func label(_ l10n: L10n) -> String {
            switch self {
            case .weekly: return l10n.t("Weekly")
            case .monthly: return l10n.t("Monthly")
            }
        }
    }

    private static let weeklyIdentifier = "com.sherrall.helper.reminder.weekly"
    private static let monthlyIdentifier = "com.sherrall.helper.reminder.monthly"

    static func requestAuthorization() async -> Bool {
        let center = UNUserNotificationCenter.current()
        let granted = try? await center.requestAuthorization(options: [.alert, .sound, .badge])
        return granted ?? false
    }

    /// 调度提醒（先清除旧的再添加）。
    static func schedule(frequency: Frequency, hour: Int, minute: Int) {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(
            withIdentifiers: [weeklyIdentifier, monthlyIdentifier]
        )

        var dateComponents = DateComponents()
        dateComponents.hour = hour
        dateComponents.minute = minute

        let identifier: String
        switch frequency {
        case .weekly:
            dateComponents.weekday = 2   // Monday
            identifier = weeklyIdentifier
        case .monthly:
            dateComponents.day = 1       // 1st of each month
            identifier = monthlyIdentifier
        }

        let content = UNMutableNotificationContent()
        content.title = L10n.shared.t("Time to reassess")
        content.body = L10n.shared.t("Take a few minutes to rate your wheel of life and see how things have shifted.")
        content.sound = .default

        let trigger = UNCalendarNotificationTrigger(dateMatching: dateComponents, repeats: true)
        let request = UNNotificationRequest(
            identifier: identifier,
            content: content,
            trigger: trigger
        )
        center.add(request)
    }

    static func cancelAll() {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(
            withIdentifiers: [weeklyIdentifier, monthlyIdentifier]
        )
    }
}
