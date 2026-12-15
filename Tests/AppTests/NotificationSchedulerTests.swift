import XCTest
import UserNotifications
import AVFoundation
@testable import Hidrata

/// Testa a ponte com o sistema: os lembretes viram notificacoes pendentes de verdade
/// (a conta de QUANDO ficam em HidrataCore; aqui e o COMO chegam no iOS).
final class NotificationSchedulerTests: XCTestCase {
    private let center = UNUserNotificationCenter.current()
    private var cal: Calendar { Calendar.current }

    override func setUp() async throws {
        // Sem permissao o iOS nao guarda nada ("Source is not authorized"). A permissao se concede uma vez,
        // pelo alerta do sistema, no teste de interface ReminderDeliveryTests (rode-o antes, ver README dos testes).
        let status = await center.notificationSettings().authorizationStatus
        try XCTSkipUnless(status == .authorized,
                          "notificacoes nao autorizadas: rode antes HidrataUITests/ReminderDeliveryTests")
        center.removeAllPendingNotificationRequests()
    }
    override func tearDown() async throws {
        center.removeAllPendingNotificationRequests()
    }

    private func replace(_ dates: [Date]) async {
        await withCheckedContinuation { c in NotificationScheduler.replaceReminders(with: dates) { c.resume() } }
    }
    private func pending() async -> [UNNotificationRequest] {
        await withCheckedContinuation { c in center.getPendingNotificationRequests { c.resume(returning: $0) } }
    }
    private func future(_ minutes: [Int]) -> [Date] {
        minutes.map { Date().addingTimeInterval(Double($0) * 60 + 5) }
    }

    func testSchedulesOneNotificationPerReminder() async {
        let dates = future([30, 60, 90])
        await replace(dates)
        let p = await pending().filter { $0.identifier.hasPrefix(NotificationScheduler.prefix) }
        XCTAssertEqual(p.count, 3)
        XCTAssertTrue(p.allSatisfy { $0.content.title == "Hora de beber água" })
        XCTAssertTrue(p.allSatisfy { !$0.content.body.isEmpty })
    }

    func testTriggerMatchesTheRequestedMomentAndDoesNotRepeat() async {
        let date = future([45])[0]
        await replace([date])
        let r = await pending().first { $0.identifier.hasPrefix(NotificationScheduler.prefix) }
        let trigger = r?.trigger as? UNCalendarNotificationTrigger
        XCTAssertNotNil(trigger, "deveria ser gatilho de calendario")
        XCTAssertEqual(trigger?.repeats, false)
        let next = trigger?.nextTriggerDate()
        XCTAssertNotNil(next)
        XCTAssertEqual(next!.timeIntervalSince(date), 0, accuracy: 1, "dispara no segundo pedido, nao no minuto cheio")
    }

    func testReplacingRemovesOldRemindersButKeepsOthers() async {
        let other = UNMutableNotificationContent(); other.title = "de outro lugar"
        try? await center.add(UNNotificationRequest(identifier: "outra.coisa", content: other,
                              trigger: UNTimeIntervalNotificationTrigger(timeInterval: 3600, repeats: false)))
        await replace(future([10, 20, 30, 40]))
        await replace(future([15, 25]))
        let all = await pending()
        let mine = all.filter { $0.identifier.hasPrefix(NotificationScheduler.prefix) }
        XCTAssertEqual(mine.count, 2, "os 4 antigos sairam, ficaram so os 2 novos")
        XCTAssertTrue(all.contains { $0.identifier == "outra.coisa" }, "nao pode apagar notificacao que nao e nossa")
    }

    func testEmptyListClearsEveryReminder() async {
        await replace(future([10, 20]))
        await replace([])
        let mine = await pending().filter { $0.identifier.hasPrefix(NotificationScheduler.prefix) }
        XCTAssertTrue(mine.isEmpty, "meta batida e sem dias a agendar: nada pendente")
    }

    func testIdentifiersAreUniqueAndBodiesRotate() async {
        await replace(future([10, 20, 30, 40, 50, 60]))
        let mine = await pending().filter { $0.identifier.hasPrefix(NotificationScheduler.prefix) }
        XCTAssertEqual(Set(mine.map(\.identifier)).count, 6)
        XCTAssertGreaterThan(Set(mine.map(\.content.body)).count, 1, "mensagens variam")
    }

    func testStaysUnderTheSystemLimitOfPendingNotifications() async {
        // O iOS guarda no maximo 64 pendentes; o agendador do app nunca passa de 60.
        let dates = (1...60).map { Date().addingTimeInterval(Double($0) * 600) }
        await replace(dates)
        let mine = await pending().filter { $0.identifier.hasPrefix(NotificationScheduler.prefix) }
        XCTAssertEqual(mine.count, 60)
    }
}

/// Sem esta opcao o iOS descarta o lembrete quando o app esta aberto.
final class ForegroundPresentationTests: XCTestCase {
    func testShowsBannerAndSoundWhileTheAppIsOpen() {
        XCTAssertTrue(ForegroundNotificationDelegate.presentationOptions.contains(.banner))
        XCTAssertTrue(ForegroundNotificationDelegate.presentationOptions.contains(.sound))
    }

    func testDelegateIsInstalledAndKeptAlive() {
        ForegroundNotificationDelegate.install()
        XCTAssertTrue(UNUserNotificationCenter.current().delegate === ForegroundNotificationDelegate.shared)
    }
}

/// O som do lembrete precisa estar dentro do app e respeitar o limite do iOS (30 s).
final class ReminderSoundTests: XCTestCase {
    func testDropSoundIsBundledAndShort() throws {
        let url = try XCTUnwrap(Bundle.main.url(forResource: "gota", withExtension: "caf"), "gota.caf fora do app")
        XCTAssertTrue(NotificationScheduler.soundFileExists)
        let file = try AVAudioFile(forReading: url)
        let seconds = Double(file.length) / file.processingFormat.sampleRate
        XCTAssertGreaterThan(seconds, 0.2)
        XCTAssertLessThan(seconds, 30, "o iOS ignora som de notificacao com mais de 30 s")
    }
}
