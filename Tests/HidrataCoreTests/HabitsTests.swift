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
