import XCTest

/// Roteiro de interface: toca nos botoes e salva capturas de tela em SHOTS_DIR.
/// Rodar com TEST_RUNNER_SHOTS_DIR=/caminho xcodebuild test ... (ver README).
class HidrataUITestCase: XCTestCase {
    var app: XCUIApplication!
    let dir = ProcessInfo.processInfo.environment["SHOTS_DIR"] ?? NSTemporaryDirectory()

    override func setUp() {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launch()
    }

    func shot(_ name: String) {
        Thread.sleep(forTimeInterval: 0.6)   // deixa animacoes terminarem
        let data = XCUIScreen.main.screenshot().pngRepresentation
        try? data.write(to: URL(fileURLWithPath: dir).appendingPathComponent("\(name).png"))
    }

    func tap(_ element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        if !element.waitForExistence(timeout: 8) {
            shot("FALHA")
            try? app.debugDescription.write(toFile: dir + "/FALHA.txt", atomically: true, encoding: .utf8)
            XCTFail("nao achei \(element)", file: file, line: line)
            return
        }
        element.tap()
    }

    func button(startingWith prefix: String, containing text: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@ AND label CONTAINS %@", prefix, text)).firstMatch
    }
}

final class SetupAndTodayTests: HidrataUITestCase {
    func testSetupThenToday() {
        shot("01-config-vazia")

        tap(app.textFields["nameField"])
        app.textFields["nameField"].typeText("Nicolas")
        tap(app.textFields["heightField"])
        app.textFields["heightField"].typeText("1,89")
        shot("02-config-digitando")

        app.scrollViews.firstMatch.swipeDown()   // fecha o teclado
        let goal = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS %@", "2,75 L")).firstMatch
        XCTAssertTrue(goal.waitForExistence(timeout: 5), "cartao da meta deveria mostrar 2,75 L")
        tap(app.buttons["bottle-750"])
        shot("03-config-garrafa-750")
        tap(app.buttons["bottle-500"])
        shot("04-config-garrafa-500")
        app.scrollViews.firstMatch.swipeUp()
        let summary = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS %@", "14 h acordado")).firstMatch
        XCTAssertTrue(summary.waitForExistence(timeout: 5), "resumo do dia deveria dizer 14 h acordado (08:00 a 22:00)")
        shot("04b-config-horarios")
        tap(app.buttons["startButton"])

        let drink = app.buttons["Registrar uma garrafa de 500 mililitros"]
        XCTAssertTrue(drink.waitForExistence(timeout: 8))
        shot("05-hoje-inicio")
        for _ in 0..<3 { drink.tap() }
        shot("06-hoje-3-garrafas")
        app.buttons["Desfazer"].tap()
        shot("07-hoje-desfez-1")
        for _ in 0..<4 { drink.tap() }
        shot("08-hoje-meta-batida")

        tap(app.tabBars.buttons["Loja"])
        shot("09-loja-com-90-pontos")
        tap(button(startingWith: "Comprar", containing: "óculos"))
        shot("10-loja-pontos-insuficientes")
    }
}

final class ShopAndThemesTests: HidrataUITestCase {
    func testBuyEquipAndThemes() {
        let drink = app.buttons["Registrar uma garrafa de 500 mililitros"]
        XCTAssertTrue(drink.waitForExistence(timeout: 8))
        for _ in 0..<3 { drink.tap() }
        shot("20-hoje-tema-padrao")

        tap(app.tabBars.buttons["Loja"])
        shot("21-loja-tema-padrao")

        for (n, item) in [("glasses", "óculos"), ("cap", "boné"), ("crown", "coroa")] {
            tap(button(startingWith: "Comprar", containing: item))
            tap(button(startingWith: "Equipar", containing: item))
            shot("22-loja-\(n)")
            tap(app.tabBars.buttons["Hoje"])
            shot("23-hoje-\(n)")
            tap(app.tabBars.buttons["Loja"])
        }

        for (n, item) in [("ocean", "Oceano"), ("sunset", "Pôr do sol"), ("mint", "Menta")] {
            tap(button(startingWith: "Comprar", containing: item))
            tap(button(startingWith: "Equipar", containing: item))
            shot("30-loja-tema-\(n)")
            tap(app.tabBars.buttons["Hoje"])
            shot("31-hoje-tema-\(n)")
            tap(app.tabBars.buttons["Loja"])
        }
    }
}

final class HabitsTabTests: HidrataUITestCase {
    func testBuyAndCheckHabits() {
        tap(app.tabBars.buttons["Hábitos"])
        XCTAssertTrue(app.descendants(matching: .any)["noHabits"].waitForExistence(timeout: 5), "sem habitos no comeco")
        shot("40-habitos-vazio")

        for item in ["Estudar", "Correr", "Academia"] {
            tap(button(startingWith: "Comprar hábito", containing: item))
        }
        shot("41-habitos-comprados")

        tap(app.buttons["habit-check-habit_study"])
        shot("42-habito-estudar-marcado")
        tap(app.buttons["habit-check-habit_run"])
        shot("43-dois-marcados")
        tap(app.buttons["habit-check-habit_run"])   // desmarca
        shot("44-correr-desmarcado")

        let streak = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS %@ OR identifier CONTAINS %@", "1 dia seguido", "1 dia seguido")).firstMatch
        XCTAssertTrue(streak.waitForExistence(timeout: 5), "estudar deveria mostrar 1 dia seguido")
        app.swipeUp()
        shot("45-habitos-loja")
    }
}

/// Alarme de ponta a ponta: o lembrete agendado chega como banner com o app em segundo plano.
final class ReminderDeliveryTests: XCTestCase {
    func testReminderBannerArrivesInTheBackground() {
        let app = XCUIApplication()
        app.launchArguments = ["-HidrataTestReminderIn", "20"]   // so existe em build Debug
        // O iOS pergunta a permissao quando o perfil e salvo.
        addUIInterruptionMonitor(withDescription: "permissao de notificacoes") { alert in
            for label in ["Permitir", "Allow", "Permitir notificações"] where alert.buttons[label].exists {
                alert.buttons[label].tap(); return true
            }
            return false
        }
        app.launch()
        let name = app.textFields["nameField"]
        XCTAssertTrue(name.waitForExistence(timeout: 10))
        name.tap(); name.typeText("Nicolas")
        let height = app.textFields["heightField"]
        height.tap(); height.typeText("1,89")
        app.staticTexts.firstMatch.tap()    // fecha o teclado
        app.buttons["startButton"].tap()
        app.tap()                            // deixa o monitor tratar o alerta de permissao
        XCTAssertTrue(app.tabBars.buttons["Hoje"].waitForExistence(timeout: 10), "entrou no app")

        XCUIDevice.shared.press(.home)       // app em segundo plano: so assim o banner aparece
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let banner = springboard.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS %@", "Hora de beber água")).firstMatch
        let arrived = banner.waitForExistence(timeout: 60)
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = "alarme"; shot.lifetime = .keepAlways; add(shot)
        if let dir = ProcessInfo.processInfo.environment["SHOTS_DIR"] {
            try? XCUIScreen.main.screenshot().pngRepresentation
                .write(to: URL(fileURLWithPath: dir).appendingPathComponent("50-alarme-banner.png"))
        }
        XCTAssertTrue(arrived, "o banner 'Hora de beber água' deveria chegar em até 60 s")
    }
}

final class HistoryAndAchievementsTests: HidrataUITestCase {
    /// Precisa do perfil, 15 dias de meta e 15 dias de historico gravados (ver run-history.sh).
    func testHistoryAndAchievementsTabs() {
        tap(app.tabBars.buttons["Histórico"])
        XCTAssertTrue(app.descendants(matching: .any)["weekChart"].waitForExistence(timeout: 8), "grafico dos 7 dias")
        let total = app.descendants(matching: .any)["stat-total"]
        XCTAssertTrue(total.waitForExistence(timeout: 5))
        XCTAssertTrue(total.label.contains("49"), "total bebido deveria ser 49 L, veio: \(total.label)")
        let goal = app.descendants(matching: .any)["stat-goal"]
        XCTAssertTrue(goal.label.contains("15"), "15 dias com meta, veio: \(goal.label)")
        shot("70-historico")
        app.swipeUp()
        XCTAssertTrue(app.descendants(matching: .any)["monthGrid"].exists, "mapa dos 30 dias")
        shot("71-historico-30-dias")

        tap(app.tabBars.buttons["Conquistas"])
        let count = app.staticTexts["achievementsCount"]
        XCTAssertTrue(count.waitForExistence(timeout: 8))
        XCTAssertEqual(count.label, "6 de 14 conquistadas")
        shot("72-conquistas")
        app.swipeUp()
        let liters50 = app.descendants(matching: .any)["ach-liters_50"]
        XCTAssertTrue(liters50.waitForExistence(timeout: 5))
        XCTAssertTrue(liters50.label.contains("49 de 50 L"), "progresso de litros, veio: \(liters50.label)")
        shot("73-conquistas-progresso")
    }
}

/// Capturas do cartao "Lembretes de hoje" nos tres estados. O perfil fica gravado entre as aberturas;
/// `-HidrataTestNowHour 23` (so Debug) finge que ja passou da hora de dormir.
final class RemindersCardTests: XCTestCase {
    let dir = ProcessInfo.processInfo.environment["SHOTS_DIR"] ?? NSTemporaryDirectory()

    private func shot(_ name: String) {
        Thread.sleep(forTimeInterval: 0.6)
        try? XCUIScreen.main.screenshot().pngRepresentation
            .write(to: URL(fileURLWithPath: dir).appendingPathComponent("\(name).png"))
    }

    private func launch(nowHour: Int? = nil) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = nowHour.map { ["-HidrataTestNowHour", "\($0)"] } ?? []
        app.launch()
        return app
    }

    func testCardInThreeStates() {
        continueAfterFailure = false
        addUIInterruptionMonitor(withDescription: "permissao de notificacoes") { alert in
            for label in ["Permitir", "Allow"] where alert.buttons[label].exists { alert.buttons[label].tap(); return true }
            return false
        }
        var app = launch()
        let name = app.textFields["nameField"]
        if name.waitForExistence(timeout: 5) {
            name.tap(); name.typeText("Nicolas")
            let height = app.textFields["heightField"]
            height.tap(); height.typeText("1,89")
            app.staticTexts.firstMatch.tap()
            app.buttons["bottle-500"].tap()
            app.buttons["startButton"].tap()
            app.tap()
        }
        XCTAssertTrue(app.tabBars.buttons["Hoje"].waitForExistence(timeout: 10))

        // 1) proximos lembretes (relogio de verdade; o teste e feito de dia)
        app.terminate(); app = launch(nowHour: 12)
        let card = app.descendants(matching: .any)["remindersCard"]
        app.swipeUp()
        XCTAssertTrue(card.waitForExistence(timeout: 8), "cartao de lembretes")
        shot("90-lembretes-proximos")

        // 2) depois da hora de dormir
        app.terminate(); app = launch(nowHour: 23)
        app.swipeUp()
        XCTAssertTrue(app.descendants(matching: .any)["remindersCard"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.descendants(matching: .any)["remindersCard"].label.contains("Voltam amanhã"),
                      "depois de dormir o cartao diz quando voltam")
        shot("91-lembretes-depois-de-dormir")

        // 3) meta batida
        app.terminate(); app = launch(nowHour: 12)
        let drink = app.buttons["Registrar uma garrafa de 500 mililitros"]
        XCTAssertTrue(drink.waitForExistence(timeout: 8))
        for _ in 0..<6 { drink.tap() }
        app.swipeUp()
        XCTAssertTrue(app.descendants(matching: .any)["remindersCard"].label.contains("Meta batida"),
                      "meta batida: sem mais lembretes")
        shot("92-lembretes-meta-batida")
    }
}
