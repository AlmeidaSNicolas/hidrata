import XCTest
import HidrataCore

/// O Keychain compartilhado de verdade (no simulador): o app e o widget guardam e leem o resumo por ele.
final class KeychainStorageTests: XCTestCase {
    private let store = KeychainStorage()

    override func setUp() {
        // limpa o que outros testes ou o proprio app deixaram
        store.save(PendingBottles(), key: PendingBottles.key)
    }

    func testSnapshotRoundTrips() {
        let snap = WidgetSnapshot(day: Calendar.current.startOfDay(for: Date()), goalMl: 2750, bottleMl: 500,
                                  bottles: 4, streak: 7, name: "Teste")
        snap.save(to: store)
        XCTAssertEqual(WidgetSnapshot.load(from: store), snap)
    }

    func testSavingAgainReplacesInsteadOfDuplicating() {
        let day = Calendar.current.startOfDay(for: Date())
        WidgetSnapshot(day: day, goalMl: 2750, bottleMl: 500, bottles: 1, streak: 0, name: "A").save(to: store)
        WidgetSnapshot(day: day, goalMl: 2750, bottleMl: 500, bottles: 2, streak: 0, name: "A").save(to: store)
        XCTAssertEqual(WidgetSnapshot.load(from: store)?.bottles, 2)
    }

    func testPendingQueueSurvivesThroughTheKeychain() {
        let t1 = Date(), t2 = Date().addingTimeInterval(30)
        PendingBottles.append(t1, to: store)
        PendingBottles.append(t2, to: store)
        XCTAssertEqual(PendingBottles.load(from: store).taps.count, 2)
        PendingBottles.remove(first: 1, from: store)
        XCTAssertEqual(PendingBottles.load(from: store).taps.count, 1)
        PendingBottles.remove(first: 5, from: store)
        XCTAssertTrue(PendingBottles.load(from: store).taps.isEmpty)
    }

    func testMissingKeyReturnsNil() {
        XCTAssertNil(store.load(WidgetSnapshot.self, key: "hidrata.nao-existe"))
    }
}
