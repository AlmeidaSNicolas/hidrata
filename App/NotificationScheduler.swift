import Foundation
import UserNotifications

/// Integracao com UNUserNotificationCenter (unica parte que fala com o sistema).
enum NotificationScheduler {
    private static let prefix = "hidrata.reminder."

    static func requestPermission() {
        UNUserNotificationCenter.current()
            .requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    /// Cancela os lembretes antigos e agenda os novos.
    static func replaceReminders(with dates: [Date]) {
        let center = UNUserNotificationCenter.current()
        center.getPendingNotificationRequests { pending in
            let old = pending.map(\.identifier).filter { $0.hasPrefix(prefix) }
            center.removePendingNotificationRequests(withIdentifiers: old)
            let messages = ["Pegue sua garrafa.", "Sua Gotinha está com sede.", "Uma garrafinha agora?"]
            for (i, date) in dates.enumerated() {
                let content = UNMutableNotificationContent()
                content.title = "Hora de beber água"
                content.body = messages[i % messages.count]
                content.sound = .default
                let comps = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: date)
                let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
                center.add(UNNotificationRequest(identifier: "\(prefix)\(i)", content: content, trigger: trigger))
            }
        }
    }
}
