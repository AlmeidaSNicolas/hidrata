import Testing
import Foundation
@testable import HidrataCore

private func makeCalendar() -> Calendar {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = TimeZone(identifier: "UTC")!
    return c
}
private func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 0, _ min: Int = 0) -> Date {
    makeCalendar().date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min))!
}
private func validate(_ name: String = "Ana", _ h: String = "1,70", _ b: String = "300") throws -> Profile {
    try ProfileValidator.validate(name: name, heightText: h, bottleText: b)
}
private func expectError(_ expected: ProfileError, _ name: String = "Ana", _ h: String = "1,70", _ b: String = "300") {
    #expect(throws: expected) { try validate(name, h, b) }
}

@Suite struct GoalCalculatorTests {
    let calc = WeightBasedGoalCalculator()

    @Test func height189WithoutWeightIs2750() {
        #expect(calc.dailyGoalMl(heightMeters: 1.89, weightKg: nil) == 2750)
    }
    @Test func withWeight() {
        #expect(calc.dailyGoalMl(heightMeters: 1.89, weightKg: 80) == 2800)
    }
    @Test func roundsToMultipleOf50() {
        for h in stride(from: 1.0, through: 2.5, by: 0.07) {
            #expect(calc.dailyGoalMl(heightMeters: h, weightKg: nil) % 50 == 0)
        }
    }
    @Test func invalidWeightFallsBackToHeightEstimate() {
        let expected = calc.dailyGoalMl(heightMeters: 1.89, weightKg: nil)
        #expect(calc.dailyGoalMl(heightMeters: 1.89, weightKg: 0) == expected)
        #expect(calc.dailyGoalMl(heightMeters: 1.89, weightKg: -5) == expected)
        #expect(calc.dailyGoalMl(heightMeters: 1.89, weightKg: .nan) == expected)
    }
}

@Suite struct ValidationTests {
    @Test func commaAndDot() throws {
        #expect(try validate("Ana", "1,89", "500").heightMeters == 1.89)
        #expect(try validate("Ana", "1.89", "500").heightMeters == 1.89)
        let p = try validate("Ana", " 1,89 ", " 500 ")
        #expect(p.heightMeters == 1.89 && p.bottleMl == 500)
    }
    @Test(arguments: ["João", "Conceição", "Inês Magalhães", "Raí", "Zoë", "  Ação  "])
    func namesWithAccentsArePreserved(name: String) throws {
        let p = try validate(name)
        #expect(p.name == name.trimmingCharacters(in: .whitespaces))
    }
    @Test(arguments: ["", "   ", "\n\t"])
    func nameEmptyOrBlank(name: String) { expectError(.emptyName, name) }

    @Test(arguments: ["", "abc", "1,8,9", "1..8", "nan", "inf", "-1,8", "1,8m", "١,٨٩", ","])
    func heightFormatFailures(h: String) { expectError(.invalidHeightFormat, "Ana", h) }

    @Test func heightRangeBoundaries() throws {
        _ = try validate("A", "1,00"); _ = try validate("A", "2,50")
        for h in ["0,99", "2,51", "0", "189"] { expectError(.heightOutOfRange, "A", h) }
    }
    @Test func bottleBoundariesAndFormat() throws {
        _ = try validate("A", "1,7", "100"); _ = try validate("A", "1,7", "2000")
        for b in ["99", "2001", "0", "-300"] { expectError(.bottleOutOfRange, "A", "1,7", b) }
        for b in ["", "abc", "1,5", "300ml"] { expectError(.invalidBottleFormat, "A", "1,7", b) }
    }
}

@Suite struct DailyProgressTests {
    private func make(_ bottle: Int, _ goal: Int, _ storage: KeyValueStorage = InMemoryStorage(),
                      _ clock: @escaping () -> Date) -> DailyProgress {
        DailyProgress(bottleMl: bottle, goalMl: goal, storage: storage, calendar: makeCalendar(), now: clock)
    }

    @Test func countsPercentAndGoal() {
        let p = make(500, 2000) { date(2026, 12, 15, 9) }
        #expect(p.bottles == 0 && !p.goalReached && p.bottlesRemaining == 4)
        p.addBottle(); p.addBottle()
        #expect(p.consumedMl == 1000 && p.percent == 0.5 && p.bottlesRemaining == 2)
        p.addBottle(); p.addBottle()
        #expect(p.goalReached && p.bottlesRemaining == 0)
        p.addBottle()
        #expect(p.percent == 1.0)
    }
    @Test func resetsOnNewDay() {
        nonisolated(unsafe) var current = date(2026, 12, 15, 22)
        let p = make(500, 2000) { current }
        p.addBottle(); p.addBottle()
        #expect(p.bottles == 2)
        current = date(2026, 12, 15, 23, 59)
        #expect(p.bottles == 2)
        current = date(2026, 12, 16, 0, 1)
        #expect(p.bottles == 0)
        p.addBottle()
        #expect(p.bottles == 1)
    }
    @Test func persistsAcrossInstances() {
        let storage = InMemoryStorage()
        make(300, 2000, storage) { date(2026, 12, 15, 10) }.addBottle()
        #expect(make(300, 2000, storage) { date(2026, 12, 15, 10) }.bottles == 1)
    }
    @Test func removeNeverNegative() {
        let p = make(300, 2000) { date(2026, 12, 15, 10) }
        p.removeBottle()
        #expect(p.bottles == 0)
    }
    @Test func remainingRoundsUpAndZeroGuard() {
        let z = make(0, 0) { date(2026, 12, 15, 10) }
        #expect(z.bottleMl == 1 && z.goalMl == 1)
        #expect(make(300, 1000) { date(2026, 12, 15, 10) }.bottlesRemaining == 4)
    }
    @Test func corruptedStorageIsIgnored() {
        final class Bad: KeyValueStorage {
            func load<T: Decodable>(_ type: T.Type, key: String) -> T? { nil }
            func save<T: Encodable>(_ value: T, key: String) {}
        }
        #expect(make(300, 1000, Bad()) { date(2026, 12, 15) }.bottles == 0)
    }
}

@Suite struct ReminderSchedulerTests {
    let cal = makeCalendar()
    let wake = TimeOfDay(hour: 8, minute: 0)
    let sleep = TimeOfDay(hour: 22, minute: 0)

    @Test func evenlySpacedInsideWindow() throws {
        let t = try ReminderScheduler.times(wake: wake, sleep: sleep, bottlesRemaining: 6, now: date(2026, 12, 15, 6), calendar: cal)
        #expect(t.count == 6)
        #expect(t.allSatisfy { $0 > date(2026, 12, 15, 8) && $0 < date(2026, 12, 15, 22) })
        #expect(t == t.sorted())
        let gaps = zip(t, t.dropFirst()).map { $1.timeIntervalSince($0) }
        #expect(gaps.allSatisfy { abs($0 - gaps[0]) < 0.001 })
    }
    @Test func startsFromNowWhenAfterWake() throws {
        let now = date(2026, 12, 15, 15)
        let t = try ReminderScheduler.times(wake: wake, sleep: sleep, bottlesRemaining: 3, now: now, calendar: cal)
        #expect(t.count == 3 && t.allSatisfy { $0 > now })
    }
    @Test func nothingRemainingOrAfterSleep() throws {
        #expect(try ReminderScheduler.times(wake: wake, sleep: sleep, bottlesRemaining: 0, now: date(2026, 12, 15, 10), calendar: cal).isEmpty)
        #expect(try ReminderScheduler.times(wake: wake, sleep: sleep, bottlesRemaining: 3, now: date(2026, 12, 15, 23), calendar: cal).isEmpty)
        #expect(try ReminderScheduler.times(wake: wake, sleep: sleep, bottlesRemaining: -2, now: date(2026, 12, 15, 10), calendar: cal).isEmpty)
    }
    @Test func failures() {
        let now = date(2026, 12, 15, 10)
        // dormir "antes" de acordar = depois da meia-noite: vale
        #expect(throws: Never.self) {
            try ReminderScheduler.times(wake: sleep, sleep: wake, bottlesRemaining: 3, now: now, calendar: cal)
        }
        #expect(throws: ReminderError.sleepNotAfterWake) {
            try ReminderScheduler.times(wake: wake, sleep: wake, bottlesRemaining: 3, now: now, calendar: cal)
        }
        #expect(throws: ReminderError.invalidTime) {
            try ReminderScheduler.times(wake: TimeOfDay(hour: 25, minute: 0), sleep: sleep, bottlesRemaining: 3, now: now, calendar: cal)
        }
    }
}
