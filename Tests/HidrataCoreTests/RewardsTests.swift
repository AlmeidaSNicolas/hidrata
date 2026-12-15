import Testing
import Foundation
@testable import HidrataCore

// Espelho de Sources/HidrataChecks (bloco "Recompensas e loja"). Nao rodado ainda: precisa do Xcode.

private func cal(_ tz: String = "UTC") -> Calendar {
    var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: tz)!; return c
}
private func day(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 0, _ mi: Int = 0) -> Date {
    cal().date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: mi))!
}

private final class Clock { var now: Date; init(_ d: Date) { now = d }
    func nextDay() { now = now.addingTimeInterval(86400) } }

private func make(_ clock: Clock, goal: Int = 1000, storage: InMemoryStorage = InMemoryStorage())
    -> (RewardsEngine, Shop, InMemoryStorage) {
    let progress = DailyProgress(bottleMl: 500, goalMl: goal, storage: storage, calendar: cal(), now: { clock.now })
    let engine = RewardsEngine(progress: progress, storage: storage, calendar: cal(), now: { clock.now })
    return (engine, Shop(engine: engine, storage: storage), storage)
}

@Suite struct RewardsTests {
    @Test func pointsPerBottleAndGoalBonusOnce() {
        let clock = Clock(day(2026, 12, 15, 10))
        let (g, _, _) = make(clock)
        #expect(g.addBottle().pointsDelta == 10)
        let e = g.addBottle()
        #expect(e.goalJustReached && g.balance == 50 && g.streak == 1)
        g.addBottle()
        #expect(g.balance == 60)          // garrafa extra: sem segundo bonus de meta
        g.settle(); g.settle()
        #expect(g.balance == 60)          // idempotente
    }

    @Test func undoRefundsAndLosesGoalBonus() {
        let clock = Clock(day(2026, 12, 15, 10))
        let (g, _, _) = make(clock)
        g.addBottle(); g.addBottle(); g.addBottle()
        g.removeBottle()
        #expect(g.balance == 50 && g.streak == 1)
        g.removeBottle()
        #expect(g.balance == 10 && g.streak == 0)
        g.addBottle()
        #expect(g.balance == 50 && g.streak == 1)
        g.removeBottle(); g.removeBottle(); g.removeBottle()
        #expect(g.balance == 0)
        g.removeBottle()
        #expect(g.balance == 0)
    }

    @Test func streakAcrossYearMilestone3AndSkippedDay() {
        let clock = Clock(day(2026, 12, 29, 9))
        let (g, _, _) = make(clock)
        var milestones: [Int] = []
        for _ in 0..<5 {
            if let m = g.addBottle().milestoneReached { milestones.append(m) }
            if let m = g.addBottle().milestoneReached { milestones.append(m) }
            clock.nextDay()
        }
        #expect(g.streak == 5 && milestones == [3])
        #expect(g.balance == 5 * 50 + 50)
        clock.nextDay()
        #expect(g.streak == 0)
        g.addBottle(); g.addBottle()
        #expect(g.streak == 1)
    }

    @Test func fifteenDayMilestoneAndUndoRevokesIt() {
        let clock = Clock(day(2027, 2, 20, 9))
        let (g, _, _) = make(clock)
        var hit15 = false
        for d in 1...15 {
            g.addBottle()
            if g.addBottle().milestoneReached == 15 { hit15 = true }
            if d < 15 { clock.nextDay() }
        }
        #expect(hit15 && g.streak == 15)
        let before = g.balance
        g.removeBottle()
        #expect(g.streak == 14 && g.balance == before - 440)
        g.addBottle()
        #expect(g.balance == before && g.streak == 15)
    }

    @Test func localMidnightTimezone() {
        let sp = cal("America/Sao_Paulo")
        var now = sp.date(from: DateComponents(year: 2026, month: 12, day: 15, hour: 23, minute: 30))!
        let st = InMemoryStorage()
        let progress = DailyProgress(bottleMl: 500, goalMl: 500, storage: st, calendar: sp, now: { now })
        let engine = RewardsEngine(progress: progress, storage: st, calendar: sp, now: { now })
        engine.addBottle()
        now = sp.date(from: DateComponents(year: 2026, month: 12, day: 16, hour: 0, minute: 30))!
        #expect(engine.streak == 1)
        engine.addBottle()
        #expect(engine.streak == 2)
    }
}

@Suite struct ShopTests {
    @Test func catalogShape() {
        #expect(ShopCatalog.items.filter { $0.price > 0 }.count == 6)
        #expect(Set(ShopCatalog.items.map(\.id)).count == ShopCatalog.items.count)
    }

    @Test func insufficientUnknownNotOwned() {
        let (g, shop, _) = make(Clock(day(2026, 12, 15, 10)))
        #expect(throws: ShopError.insufficientPoints) { try shop.buy("skin_glasses") }
        #expect(throws: ShopError.unknownItem) { try shop.buy("nao_existe") }
        #expect(throws: ShopError.notOwned) { try shop.equip("skin_glasses") }
        #expect(g.balance == 0)
    }

    @Test func buyEquipAndRepeat() throws {
        let clock = Clock(day(2026, 12, 15, 10))
        let (g, shop, st) = make(clock)
        for _ in 0..<4 { g.addBottle(); g.addBottle(); clock.nextDay() }
        #expect(g.balance == 250)
        let glasses = ShopCatalog.item(id: "skin_glasses")!
        try shop.buy("skin_glasses")
        #expect(g.balance == 100 && shop.state(of: glasses) == .owned)
        #expect(throws: ShopError.alreadyOwned) { try shop.buy("skin_glasses") }
        #expect(g.balance == 100)
        try shop.equip("skin_glasses")
        #expect(shop.state(of: glasses) == .equipped)
        #expect(shop.equippedId(for: .theme) == ShopCatalog.defaultThemeId)
        try shop.equip(ShopCatalog.defaultSkinId)
        #expect(shop.state(of: glasses) == .owned)
        #expect(Shop(engine: g, storage: st).state(of: glasses) == .owned)
        g.removeBottle()
        #expect(g.balance >= 0)
    }

    @Test func staleEquippedFallsBackToDefault() {
        struct Fake: Codable { var owned: [String]; var equipped: [String: String] }
        let st = InMemoryStorage()
        st.save(Fake(owned: ["skin_fantasma"], equipped: ["skin": "skin_fantasma", "theme": "skin_glasses"]), key: "hidrata.shop")
        let (_, shop, _) = make(Clock(day(2026, 12, 15)), storage: st)
        #expect(shop.equippedId(for: .skin) == ShopCatalog.defaultSkinId)
        #expect(shop.equippedId(for: .theme) == ShopCatalog.defaultThemeId)
    }
}
