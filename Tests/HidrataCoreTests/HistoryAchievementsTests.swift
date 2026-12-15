import Testing
import Foundation
@testable import HidrataCore

// Espelho de Sources/HidrataChecks (blocos "Historico" e "Conquistas").

private func cal() -> Calendar {
    var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "UTC")!; return c
}
private func day(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 0) -> Date {
    cal().date(from: DateComponents(year: y, month: m, day: d, hour: h))!
}
private final class Clock { var now: Date; init(_ d: Date) { now = d }
    func nextDay(_ n: Int = 1) { now = now.addingTimeInterval(86400 * Double(n)) } }

private func make(_ clock: Clock) -> (RewardsEngine, Shop, HabitsEngine, InMemoryStorage) {
    let st = InMemoryStorage()
    let progress = DailyProgress(bottleMl: 500, goalMl: 1000, storage: st, calendar: cal(), now: { clock.now })
    let engine = RewardsEngine(progress: progress, storage: st, calendar: cal(), now: { clock.now })
    return (engine, Shop(engine: engine, storage: st),
            HabitsEngine(engine: engine, storage: st, calendar: cal(), now: { clock.now }), st)
}

@Suite struct HistoryTests {
    @Test func startsEmptyWithSevenBlankDays() {
        let clock = Clock(day(2026, 12, 1, 10))
        let h = HistoryStore(storage: InMemoryStorage(), calendar: cal(), now: { clock.now })
        #expect(h.records.isEmpty && h.stats == HistoryStats())
        let days = h.lastDays(7)
        #expect(days.count == 7 && days.allSatisfy { $0.bottles == 0 && !$0.goalReached })
        #expect(cal().isDate(days[6].day, inSameDayAs: clock.now))
    }

    @Test func recordsUpdatesAndRemovesToday() {
        let clock = Clock(day(2026, 12, 1, 10))
        let h = HistoryStore(storage: InMemoryStorage(), calendar: cal(), now: { clock.now })
        h.record(bottles: 0, bottleMl: 500, goalMl: 2750)
        #expect(h.records.isEmpty)
        h.record(bottles: 6, bottleMl: 500, goalMl: 2750)
        #expect(h.stats.totalMl == 3000 && h.stats.totalBottles == 6 && h.stats.daysGoalReached == 1)
        h.record(bottles: 7, bottleMl: 500, goalMl: 2750)
        #expect(h.records.count == 1 && h.stats.totalMl == 3500)
        h.record(bottles: 0, bottleMl: 500, goalMl: 2750)
        #expect(h.records.isEmpty)
    }

    @Test func statsAcrossDaysAndFilledGaps() {
        let clock = Clock(day(2026, 12, 1, 10))
        let st = InMemoryStorage()
        let h = HistoryStore(storage: st, calendar: cal(), now: { clock.now })
        h.record(bottles: 7, bottleMl: 500, goalMl: 2750)
        clock.nextDay()
        h.record(bottles: 3, bottleMl: 500, goalMl: 2750)
        #expect(h.stats.totalMl == 5000 && h.stats.daysGoalReached == 1 && h.stats.bestDayMl == 3500 && h.stats.averageMl == 2500)
        let three = h.lastDays(3)
        #expect(three[0].bottles == 0 && three[0].goalMl == 2750 && three[0].bottleMl == 500 && !three[0].goalReached)
        #expect(three[1].bottles == 7 && three[2].bottles == 3)
        #expect(three[1].percent == 1 && abs(three[2].percent - 1500.0 / 2750.0) < 0.0001)
        #expect(HistoryStore(storage: st, calendar: cal(), now: { clock.now }).records.count == 2)
    }

    @Test func keepsAtMost400Days() {
        let clock = Clock(day(2026, 1, 1, 10))
        let h = HistoryStore(storage: InMemoryStorage(), calendar: cal(), now: { clock.now })
        for _ in 0..<405 { clock.nextDay(); h.record(bottles: 1, bottleMl: 500, goalMl: 2750) }
        #expect(h.records.count == 400)
    }
}

@Suite struct AchievementTests {
    @Test func catalogStartsLocked() {
        let all = AchievementCatalog.evaluate(AchievementStats())
        #expect(all.count == 14 && Set(all.map(\.id)).count == 14)
        #expect(all.allSatisfy { !$0.unlocked && $0.progress == 0 && !$0.def.symbol.isEmpty && !$0.def.detail.isEmpty })
    }

    @Test func unlocksByValueAndShowsProgress() {
        var s = AchievementStats()
        s.bottles = 1; s.bestStreak = 3; s.totalMl = 1500
        let r = AchievementCatalog.evaluate(s)
        func a(_ id: String) -> Achievement { r.first { $0.id == id }! }
        #expect(a("first_bottle").unlocked && a("streak_3").unlocked && !a("streak_7").unlocked && !a("first_goal").unlocked)
        #expect(abs(a("streak_7").progress - 3.0 / 7.0) < 0.0001 && a("streak_7").progressText == "3 de 7 dias")
        #expect(a("liters_10").progressText == "1,5 de 10 L")
        #expect(a("first_goal").progressText == "0 de 1 dia" && a("first_bottle").progressText == "1 de 1 garrafa")
        s.totalMl = 10_000
        #expect(AchievementCatalog.evaluate(s).first { $0.id == "liters_10" }!.unlocked)
    }

    @Test func statsFromEnginesAndBestStreaksStick() throws {
        let clock = Clock(day(2026, 12, 1, 10))
        let (g, shop, h, _) = make(clock)
        #expect(g.goalDaysTotal == 0 && h.bestWaterStreak == 0 && h.bestHabitStreak == 0 && shop.paidOwnedCount == 0)
        for _ in 0..<15 { g.addBottle(); g.addBottle(); clock.nextDay() }
        #expect(g.goalDaysTotal == 15 && h.bestWaterStreak == 15)
        try h.buy("habit_study")
        try h.toggleCheck("habit_study")
        clock.nextDay()
        try h.toggleCheck("habit_study")
        #expect(h.bestHabitStreak == 2)
        clock.nextDay(5)
        #expect(h.streak(for: "habit_study") == 0 && h.bestHabitStreak == 2)
        #expect(g.streak == 0 && h.bestWaterStreak == 15)
        try shop.buy("skin_glasses")
        #expect(shop.paidOwnedCount == 1)
    }

    @Test func oldSavedHabitsDataStillDecodes() throws {
        let old = Data(#"{"owned":["habit_study"],"bestWaterStreak":3,"checks":{}}"#.utf8)
        let d = try JSONDecoder().decode(HabitsData.self, from: old)
        #expect(d.owned == ["habit_study"] && d.bestWaterStreak == 3 && d.bestHabitStreak == nil)
    }
}
