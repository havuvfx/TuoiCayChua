import Foundation
import UserNotifications
import BackgroundTasks

/// Quản lý thông báo nhắc tưới cây hàng ngày, chạy hoàn toàn local trên máy (UNUserNotificationCenter).
final class NotificationManager {
    static let shared = NotificationManager()
    private init() {}

    static let backgroundTaskIdentifier = "com.plantwater.dailyCheck"
    static let reminderHour = 8
    static let reminderMinute = 0

    func requestAuthorization() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { granted, error in
            if let error {
                print("Notification auth error: \(error)")
            }
        }
    }

    /// Xoá hết thông báo cũ của các khu vực và đặt lại thông báo hôm nay cho khu vực đang quá hạn.
    func refreshDailyNotifications(for zones: [Zone]) {
        let center = UNUserNotificationCenter.current()
        let idsToRemove = zones.map { "zone.\($0.id.uuidString)" }
        center.removePendingNotificationRequests(withIdentifiers: idsToRemove)

        for zone in zones where zone.isOverdue {
            scheduleNotification(for: zone)
        }
    }

    private func scheduleNotification(for zone: Zone) {
        let content = UNMutableNotificationContent()
        content.title = severityTitle(for: zone.severity)
        content.body = RoastMessages.message(for: zone)
        content.sound = .default

        var trigger: UNNotificationTrigger
        let now = Date()
        var fireComponents = Calendar.current.dateComponents([.year, .month, .day], from: now)
        fireComponents.hour = Self.reminderHour
        fireComponents.minute = Self.reminderMinute

        if let fireDate = Calendar.current.date(from: fireComponents), fireDate > now {
            trigger = UNCalendarNotificationTrigger(dateMatching: fireComponents, repeats: false)
        } else {
            trigger = UNTimeIntervalNotificationTrigger(timeInterval: 10, repeats: false)
        }

        let request = UNNotificationRequest(
            identifier: "zone.\(zone.id.uuidString)",
            content: content,
            trigger: trigger
        )
        UNUserNotificationCenter.current().add(request)
    }

    private func severityTitle(for severity: Zone.Severity) -> String {
        switch severity {
        case .ok: return "Cây vẫn ổn"
        case .mild: return "Nhắc nhẹ thôi"
        case .bad: return "Cây đang kêu cứu"
        case .critical: return "BÁO ĐỌNG ĐỎCÉN"
        }
    }

    func registerBackgroundTask(zoneProvider: @escaping () -> [Zone]) {
        BGTaskScheduler.shared.register(forTaskWithIdentifier: Self.backgroundTaskIdentifier, using: nil) { task in
            self.refreshDailyNotifications(for: zoneProvider())
            self.scheduleNextBackgroundRefresh()
            task.setTaskCompleted(success: true)
        }
        scheduleNextBackgroundRefresh()
    }

    func scheduleNextBackgroundRefresh() {
        let request = BGAppRefreshTaskRequest(identifier: Self.backgroundTaskIdentifier)
        request.earliestBeginDate = Date(timeIntervalSinceNow: 6 * 60 * 60)
        try? BGTaskScheduler.shared.submit(request)
    }
}
