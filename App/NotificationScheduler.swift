import Foundation
import UserNotifications

/// Integracao com UNUserNotificationCenter (unica parte que fala com o sistema).
enum NotificationScheduler {
    static let prefix = "hidrata.reminder."
    /// Gota caindo, gerada por `Tools/make_drop_sound.py` (o iOS aceita ate 30 s em .caf/.wav/.aiff).
    static let soundFile = "gota.caf"
    /// Se o arquivo nao estiver no app, o iOS tocaria o som padrao sem avisar; aqui isso fica explicito e testavel.
    static var soundFileExists: Bool { Bundle.main.url(forResource: "gota", withExtension: "caf") != nil }

    static func requestPermission() {
        UNUserNotificationCenter.current()
            .requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    /// Cancela os lembretes antigos e agenda os novos.
    static func replaceReminders(with dates: [Date], completion: (() -> Void)? = nil) {
        let center = UNUserNotificationCenter.current()
        center.getPendingNotificationRequests { pending in
            let old = pending.map(\.identifier).filter { $0.hasPrefix(prefix) }
            center.removePendingNotificationRequests(withIdentifiers: old)
            let messages = ["Pegue sua garrafa.", "Sua Gotinha está com sede.", "Uma garrafinha agora?"]
            for (i, date) in dates.enumerated() {
                let content = UNMutableNotificationContent()
                content.title = "Hora de beber água"
                content.body = messages[i % messages.count]
                content.sound = soundFileExists ? UNNotificationSound(named: UNNotificationSoundName(soundFile)) : .default
                let comps = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute, .second], from: date)
                let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
                center.add(UNNotificationRequest(identifier: "\(prefix)\(i)", content: content, trigger: trigger))
            }
            // O add acima e assincrono mas ordenado; este bloco roda depois dele na mesma fila do centro.
            center.getPendingNotificationRequests { _ in completion?() }
        }
    }
}

/// Sem delegate, o iOS descarta a notificacao quando o app esta aberto (nem banner, nem som).
/// Este delegate manda mostrar os dois tambem em primeiro plano.
final class ForegroundNotificationDelegate: NSObject, UNUserNotificationCenterDelegate {
    /// `UNUserNotificationCenter.delegate` e fraco: a referencia forte fica aqui.
    static let shared = ForegroundNotificationDelegate()
    static let presentationOptions: UNNotificationPresentationOptions = [.banner, .sound]

    static func install() { UNUserNotificationCenter.current().delegate = shared }

    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler(Self.presentationOptions)
    }
}
