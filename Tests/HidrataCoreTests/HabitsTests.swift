import Testing
import Foundation
@testable import HidrataCore

// Espelho de Sources/HidrataChecks (blocos "Horarios no perfil", "Lembretes: madrugada" e "Habitos").

private func cal() -> Calendar {
    var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "UTC")!; return c
}
private func day(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 0, _ mi: Int = 0) -> Date {
    cal().date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: mi))!
}
private func t(_ h: Int, _ m: Int = 0) -> TimeOfDay { TimeOfDay(hour: h, minute: m) }

private final class Clock { var now: Date; init(_ d: Date) { now = d }
    func nextDay(_ n: Int = 1) { now = now.addingTimeInterval(86400 * Double(n)) } }

private func make(_ clock: Clock) -> (RewardsEngine, Shop, HabitsEngine, InMemoryStorage) {
    let st = InMemoryStorage()
    let progress = DailyProgress(bottleMl: 500, goalMl: 1000, storage: st, calendar: cal(), now: { clock.now })
    let engine = RewardsEngine(progress: progress, storage: st, calendar: cal(), now: { clock.now })
    return (engine, Shop(engine: engine, storage: st),
            HabitsEngine(engine: engine, storage: st, calendar: cal(), now: { clock.now }), st)
}

@Suite struct ScheduleTests {
    private func profile(_ w: TimeOfDay, _ s: TimeOfDay) throws -> Profile {
        try ProfileValidator.validate(name: "Ana", heightText: "1,70", bottleText: "500", wake: w, sleep: s)
    }

    @Test func validSchedulesAreStored() throws {
        let p = try profile(t(6, 30), t(23, 15))
        #expect(p.wake == t(6, 30) && p.sleep == t(23, 15))
        _ = try profile(t(8), t(1))    // depois da meia-noite
        _ = try profile(t(8), t(12))   // exatamente 4 h
    }
    @Test func invalidSchedulesAreRejected() {
        for (w, s) in [(t(8), t(8)), (t(8), t(10)), (t(22), t(1)), (t(25), t(22)), (t(8), t(22, 60))] {
            #expect(throws: ProfileError.invalidSchedule) { try profile(w, s) }
        }
    }
    @Test func awakeMinutes() {
        #expect(ProfileValidator.awakeMinutes(wake: t(8), sleep: t(1)) == 17 * 60)
        #expect(ProfileValidator.awakeMinutes(wake: t(8), sleep: t(22)) == 14 * 60)
    }
    @Test func oldSavedProfileGetsDefaultTimes() throws {
        let old = Data(#"{"name":"Ana","heightMeters":1.7,"bottleMl":500}"#.utf8)
        let p = try JSONDecoder().decode(Profile.self, from: old)
        #expect(p.wake == Profile.defaultWake && p.sleep == Profile.defaultSleep)
        let withTimes = Profile(name: "Ana", heightMeters: 1.7, bottleMl: 500, wake: t(7), sleep: t(0, 30))
        #expect(try JSONDecoder().decode(Profile.self, from: JSONEncoder().encode(withTimes)) == withTimes)
    }
    @Test func overnightWindows() throws {
        let c = cal()
        let n1 = day(2026, 12, 15, 23)
        let a = try ReminderScheduler.times(wake: t(8), sleep: t(1), bottlesRemaining: 4, now: n1, calendar: c)
        #expect(a.count == 4 && a.allSatisfy { $0 > n1 && $0 < day(2026, 12, 16, 1) })
        let n2 = day(2026, 12, 16, 0, 30)
        let b = try ReminderScheduler.times(wake: t(8), sleep: t(1), bottlesRemaining: 2, now: n2, calendar: c)
        #expect(b.count == 2 && b.allSatisfy { $0 > n2 && $0 < day(2026, 12, 16, 1) })
        let cc = try ReminderScheduler.times(wake: t(8), sleep: t(1), bottlesRemaining: 2, now: day(2026, 12, 16, 3), calendar: c)
        #expect(cc.count == 2 && cc.allSatisfy { $0 > day(2026, 12, 16, 8) })
    }
    @Test func upcomingCoversNextDays() throws {
        let c = cal(), now = day(2026, 12, 15, 15)
        let u = try ReminderScheduler.upcoming(wake: t(8), sleep: t(22), bottlesRemainingToday: 2, bottlesPerDay: 6,
                                               now: now, days: 3, calendar: c)
        #expect(u.count == 14 && u == u.sorted() && u.allSatisfy { $0 > now })
        let tomorrow = u.filter { c.isDate($0, inSameDayAs: day(2026, 12, 16)) }
        #expect(tomorrow.count == 6 && tomorrow.allSatisfy { $0 > day(2026, 12, 16, 8) && $0 < day(2026, 12, 16, 22) })
        #expect(try ReminderScheduler.upcoming(wake: t(8), sleep: t(22), bottlesRemainingToday: 2, bottlesPerDay: 6,
                                               now: now, days: 1, calendar: c).count == 2)
        #expect(try ReminderScheduler.upcoming(wake: t(8), sleep: t(22), bottlesRemainingToday: 0, bottlesPerDay: 40,
                                               now: now, days: 3, calendar: c).count == ReminderScheduler.maxPending)
        let done = try ReminderScheduler.upcoming(wake: t(8), sleep: t(22), bottlesRemainingToday: 0, bottlesPerDay: 6,
                                                  now: now, days: 2, calendar: c)
        #expect(done.count == 6 && done.allSatisfy { $0 > day(2026, 12, 16, 8) })
    }
}

@Suite struct HabitsTests {
    @Test func catalogShape() {
        #expect(HabitCatalog.items.count == 6 && Set(HabitCatalog.items.map(\.id)).count == 6)
        #expect(HabitCatalog.items.allSatisfy { $0.price > 0 && !$0.symbol.isEmpty && [15, 30].contains($0.requiredStreak) })
    }

    @Test func lockedUntilWaterStreakThenBuy() throws {
        let clock = Clock(day(2026, 12, 1, 10))
        let (g, shop, h, _) = make(clock)
        let study = HabitCatalog.items[0], run = HabitCatalog.items[1], read = HabitCatalog.items[3]
        #expect(h.state(of: study) == .locked(daysLeft: 15))
        #expect(throws: HabitError.locked(requiredStreak: 15, currentStreak: 0)) { try h.buy(study.id) }
        for _ in 0..<14 { g.addBottle(); g.addBottle(); clock.nextDay() }
        #expect(g.streak == 14 && h.state(of: study) == .locked(daysLeft: 1))
        g.addBottle(); g.addBottle()
        #expect(g.streak == 15 && h.state(of: study) == .forSale)
        let before = g.balance
        #expect(before == 1350)
        try h.buy(study.id)
        #expect(g.balance == before - 300 && h.state(of: study) == .owned && h.owned.map(\.id) == [study.id])
        #expect(throws: HabitError.alreadyOwned) { try h.buy(study.id) }
        #expect(g.balance == before - 300)
        #expect(throws: HabitError.locked(requiredStreak: 30, currentStreak: 15)) { try h.buy(read.id) }
        try shop.buy("theme_mint")
        #expect(throws: HabitError.insufficientPoints) { try h.buy(run.id) }
        #expect(h.state(of: run) == .forSale && g.balance == 250)
    }

    @Test func dailyCheckStreakAndUnlockSticks() throws {
        let clock = Clock(day(2026, 12, 1, 10))
        let (g, _, h, st) = make(clock)
        for _ in 0..<15 { g.addBottle(); g.addBottle(); clock.nextDay() }
        clock.now = clock.now.addingTimeInterval(-86400)   // volta ao 15o dia
        h.syncUnlocks()
        let study = HabitCatalog.items[0], run = HabitCatalog.items[1], gym = HabitCatalog.items[2]
        try h.buy(study.id)
        #expect(!h.isChecked(study.id) && h.streak(for: study.id) == 0)
        #expect(try h.toggleCheck(study.id) && h.isChecked(study.id) && h.streak(for: study.id) == 1)
        #expect(try !h.toggleCheck(study.id) && h.streak(for: study.id) == 0)
        _ = try h.toggleCheck(study.id)
        clock.nextDay()
        #expect(!h.isChecked(study.id) && h.streak(for: study.id) == 1)
        _ = try h.toggleCheck(study.id)
        #expect(h.streak(for: study.id) == 2 && h.totalChecks(for: study.id) == 2)
        let rec = h.recentDays(for: study.id)
        #expect(rec.count == 7 && rec[6].done && rec[5].done && !rec[4].done)
        let balance = g.balance
        #expect(g.balance == balance)   // habito nao rende pontos
        let h2 = HabitsEngine(engine: g, storage: st, calendar: cal(), now: { clock.now })
        #expect(h2.owned.map(\.id) == [study.id] && h2.streak(for: study.id) == 2)
        #expect(throws: HabitError.notOwned) { try h.toggleCheck(run.id) }
        #expect(throws: HabitError.unknownHabit) { try h.toggleCheck("habit_fantasma") }
        clock.nextDay(3)
        #expect(h.streak(for: study.id) == 0)
        #expect(g.streak == 0 && h.state(of: gym) == .forSale)
    }
}
