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

    @Test func pendingTapsAreAppliedOnlyToTheirDay() {
        let c = cal(), tomorrow = day(2026, 12, 16, 9)
        let s = snap()
        #expect(s.applying(pending: [], on: today, calendar: c) == s)
        let two = s.applying(pending: [today, today.addingTimeInterval(60)], on: today, calendar: c)
        #expect(two.bottles == 5 && two.streak == 5)
        #expect(s.applying(pending: [day(2026, 12, 14, 20)], on: today, calendar: c) == s)
        let next = s.applying(pending: [tomorrow], on: tomorrow, calendar: c)
        #expect(next.bottles(on: tomorrow, calendar: c) == 1 && next.day == c.startOfDay(for: tomorrow))
    }

    @Test func pendingQueueAppendsRemovesOldestAndIsCapped() {
        let st = InMemoryStorage(), tomorrow = day(2026, 12, 16, 9)
        #expect(PendingBottles.load(from: st).taps.isEmpty)
        PendingBottles.append(today, to: st); PendingBottles.append(tomorrow, to: st); PendingBottles.append(tomorrow, to: st)
        PendingBottles.remove(first: 2, from: st)
        #expect(PendingBottles.load(from: st).taps == [tomorrow])
        PendingBottles.remove(first: 99, from: st)
        #expect(PendingBottles.load(from: st).taps.isEmpty)
        PendingBottles.remove(first: -3, from: st)
        for _ in 0..<250 { PendingBottles.append(today, to: st) }
        #expect(PendingBottles.load(from: st).taps.count == PendingBottles.maxTaps)
    }

    @Test func pastBottlesGoToHistoryWithoutTouchingToday() {
        var now = day(2026, 12, 15, 10)
        let h = HistoryStore(storage: InMemoryStorage(), calendar: cal(), now: { now })
        h.addPastBottle(on: day(2026, 12, 14, 22), bottleMl: 500, goalMl: 2750)
        h.addPastBottle(on: day(2026, 12, 14, 23), bottleMl: 500, goalMl: 2750)
        #expect(h.records.count == 1 && h.records[0].bottles == 2)
        h.record(bottles: 3, bottleMl: 500, goalMl: 2750)
        now = day(2026, 12, 15, 11)
        h.addPastBottle(on: day(2026, 12, 14, 8), bottleMl: 500, goalMl: 2750)
        #expect(h.records.count == 2 && h.records[0].bottles == 3 && h.records[1].bottles == 3)
    }
}
