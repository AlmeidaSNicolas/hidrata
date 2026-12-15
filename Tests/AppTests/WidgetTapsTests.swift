import XCTest
import HidrataCore
@testable import Hidrata

/// A orquestracao do botao "+ garrafa" do widget dentro do app: o que acontece com a fila quando o app abre.
/// As pecas (fila, resumo, historico) ja tem testes no HidrataCore; aqui e a decisao "toque de hoje ou de outro dia".
@MainActor
final class WidgetTapsTests: XCTestCase {
    private var widgetStore: InMemoryStorage!
    private var calendar: Calendar { Calendar.current }
    private var yesterday: Date { calendar.date(byAdding: .day, value: -1, to: Date())! }

    override func setUp() {
        widgetStore = InMemoryStorage()
    }

    /// Modelo novo, sem perfil; o perfil e salvo depois para o app "abrir" com a fila ja cheia.
    private func makeModel() -> AppModel {
        AppModel(storage: InMemoryStorage(), widgetStore: widgetStore)
    }

    private func setUpProfile(_ model: AppModel) {
        let error = model.saveProfile(name: "Ana", height: "1,75", bottle: "500",
                                      wake: TimeOfDay(hour: 8, minute: 0), sleep: TimeOfDay(hour: 22, minute: 0))
        XCTAssertNil(error)
    }

    private var queued: [Date] { PendingBottles.load(from: widgetStore).taps }

    func testTapsFromTodayBecomeRealBottlesAndTheQueueIsEmptied() {
        PendingBottles.append(Date(), to: widgetStore)
        PendingBottles.append(Date(), to: widgetStore)
        let model = makeModel()
        setUpProfile(model)
        XCTAssertEqual(model.bottles, 2)
        XCTAssertEqual(model.balance, 20, "2 garrafas = 20 pontos")
        XCTAssertTrue(queued.isEmpty)
    }

    func testTapFromAnotherDayGoesOnlyToHistoryWithoutPoints() {
        PendingBottles.append(yesterday, to: widgetStore)
        let model = makeModel()
        setUpProfile(model)
        XCTAssertEqual(model.bottles, 0)
        XCTAssertEqual(model.balance, 0)
        let days = model.historyDays(2)
        XCTAssertEqual(days.first?.bottles, 1, "ontem aparece no historico")
        XCTAssertEqual(days.last?.bottles, 0)
        XCTAssertTrue(queued.isEmpty)
    }

    func testMixedQueueSplitsTodayAndPastDays() {
        PendingBottles.append(yesterday, to: widgetStore)
        PendingBottles.append(Date(), to: widgetStore)
        let model = makeModel()
        setUpProfile(model)
        XCTAssertEqual(model.bottles, 1)
        XCTAssertEqual(model.historyDays(2).first?.bottles, 1)
        XCTAssertTrue(queued.isEmpty)
    }

    func testWithoutProfileTheQueueIsLeftUntouched() {
        PendingBottles.append(Date(), to: widgetStore)
        let model = makeModel()
        model.refresh()
        XCTAssertEqual(queued.count, 1, "sem perfil nao ha onde lancar: a fila espera")
        XCTAssertEqual(model.bottles, 0)
    }

    func testEmptyQueueChangesNothing() {
        let model = makeModel()
        setUpProfile(model)
        model.refresh()
        XCTAssertEqual(model.bottles, 0)
        XCTAssertTrue(queued.isEmpty)
    }

    func testPublishedSummaryIncludesTheRecordedTaps() {
        PendingBottles.append(Date(), to: widgetStore)
        let model = makeModel()
        setUpProfile(model)
        let snap = WidgetSnapshot.load(from: widgetStore)
        XCTAssertEqual(snap?.bottles(on: Date()), 1)
        XCTAssertEqual(snap?.name, "Ana")
    }
}
