import Testing
import Foundation
@testable import HidrataCore

// Espelho de Sources/HidrataChecks (bloco "Resumo para widgets").

private func cal() -> Calendar {
    var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "UTC")!; return c
}
private func day(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 0) -> Date {
    cal().date(from: DateComponents(year: y, month: m, day: d, hour: h))!
}

@Suite struct WidgetSnapshotTests {
    private let today = day(2026, 12, 15, 10)
    private func snap(bottles: Int = 3) -> WidgetSnapshot {
        WidgetSnapshot(day: today, goalMl: 2750, bottleMl: 500, bottles: bottles, streak: 5, name: "Ana")
    }

    @Test func todayNumbers() {
        let s = snap(), c = cal()
        #expect(s.consumedMl(on: today, calendar: c) == 1500 && s.bottles(on: today, calendar: c) == 3)
        #expect(abs(s.percent(on: today, calendar: c) - 1500.0 / 2750.0) < 0.0001)
        #expect(!s.goalReached(on: today, calendar: c) && s.bottlesRemaining(on: today, calendar: c) == 3)
        let d = snap(bottles: 6)
        #expect(d.goalReached(on: today, calendar: c) && d.bottlesRemaining(on: today, calendar: c) == 0 && d.percent(on: today, calendar: c) == 1)
        let over = WidgetSnapshot(day: today, goalMl: 1000, bottleMl: 500, bottles: 9, streak: 0, name: "")
        #expect(over.percent(on: today, calendar: c) == 1)
    }

    @Test func anotherDayStartsFromZero() {
        let s = snap(), c = cal(), tomorrow = day(2026, 12, 16, 8)
        #expect(s.bottles(on: tomorrow, calendar: c) == 0 && s.percent(on: tomorrow, calendar: c) == 0)
        #expect(s.bottlesRemaining(on: tomorrow, calendar: c) == 6)
    }

    @Test func streakBreaksAfterAWholeDayWithoutOpening() {
        let s = snap(), c = cal()
        #expect(s.streak(on: today, calendar: c) == 5 && s.streak(on: day(2026, 12, 16, 8), calendar: c) == 5)
        #expect(s.streak(on: day(2026, 12, 17, 9), calendar: c) == 0)
    }

    @Test func litersTextUsesCommaAndTrimsZeros() {
        #expect(WidgetSnapshot.litersText(2750) == "2,75" && WidgetSnapshot.litersText(1500) == "1,5")
        #expect(WidgetSnapshot.litersText(3000) == "3" && WidgetSnapshot.litersText(0) == "0")
    }

    @Test func savesAndLoadsAndClampsInvalidValues() {
        let st = InMemoryStorage()
        #expect(WidgetSnapshot.load(from: st) == nil)
        snap().save(to: st)
        #expect(WidgetSnapshot.load(from: st) == snap())
        let weird = WidgetSnapshot(day: today, goalMl: 0, bottleMl: 0, bottles: -2, streak: -1, name: "x")
        #expect(weird.goalMl == 1 && weird.bottleMl == 1 && weird.bottles == 0 && weird.streak == 0)
        #expect(WidgetSnapshot.keychainGroupSuffix.hasPrefix("dev."))
    }
}
