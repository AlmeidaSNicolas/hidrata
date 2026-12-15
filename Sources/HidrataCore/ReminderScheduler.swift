import Foundation

public struct TimeOfDay: Equatable, Codable {
    public let hour: Int
    public let minute: Int
    public init(hour: Int, minute: Int) { self.hour = hour; self.minute = minute }
    var isValid: Bool { (0..<24).contains(hour) && (0..<60).contains(minute) }
    public var minutesSinceMidnight: Int { hour * 60 + minute }
}

public enum ReminderError: Error, Equatable {
    case invalidTime
    case sleepNotAfterWake   // acordar e dormir no mesmo horario (janela zero)
}

public enum ReminderScheduler {
    /// Limite do iOS: 64 notificacoes pendentes. Deixamos folga.
    public static let maxPending = 60

    /// Distribui `bottlesRemaining` lembretes igualmente entre max(agora, acordar) e dormir.
    /// Dormir "antes" de acordar (ex: acorda 08:00, dorme 01:00) significa depois da meia-noite.
    /// Sem garrafas faltando, ou sem janela restante, devolve [].
    public static func times(wake: TimeOfDay, sleep: TimeOfDay, bottlesRemaining: Int,
                             now: Date, calendar: Calendar = .current) throws -> [Date] {
        try validate(wake, sleep)
        guard bottlesRemaining > 0 else { return [] }
        // A janela de ontem (se dorme depois da meia-noite) ainda pode estar aberta; depois a de hoje.
        for offset in [-1, 0] {
            guard let ref = calendar.date(byAdding: .day, value: offset, to: now),
                  let w = try window(on: ref, wake: wake, sleep: sleep, calendar: calendar),
                  now < w.sleep else { continue }
            let start = max(now, w.wake)
            guard start < w.sleep else { return [] }
            return spread(bottlesRemaining, from: start, to: w.sleep)
        }
        return []
    }

    /// Lembretes de hoje (o que falta) mais os dias seguintes com a meta cheia. Assim o app
    /// continua lembrando mesmo se a pessoa nao abri-lo amanha. Reagendado a cada abertura.
    public static func upcoming(wake: TimeOfDay, sleep: TimeOfDay,
                                bottlesRemainingToday: Int, bottlesPerDay: Int,
                                now: Date, days: Int = 3, calendar: Calendar = .current) throws -> [Date] {
        var result = try times(wake: wake, sleep: sleep, bottlesRemaining: bottlesRemainingToday,
                               now: now, calendar: calendar)
        if bottlesPerDay > 0, days > 1 {
            for offset in 1..<days {
                guard let ref = calendar.date(byAdding: .day, value: offset, to: now),
                      let w = try window(on: ref, wake: wake, sleep: sleep, calendar: calendar) else { continue }
                result += spread(bottlesPerDay, from: w.wake, to: w.sleep)
            }
        }
        return Array(result.prefix(maxPending))
    }

    // MARK: privado

    private static func validate(_ wake: TimeOfDay, _ sleep: TimeOfDay) throws {
        guard wake.isValid, sleep.isValid else { throw ReminderError.invalidTime }
        guard wake.minutesSinceMidnight != sleep.minutesSinceMidnight else { throw ReminderError.sleepNotAfterWake }
    }

    /// Janela acordado que COMECA no dia de `day`; termina no dia seguinte se dorme depois da meia-noite.
    private static func window(on day: Date, wake: TimeOfDay, sleep: TimeOfDay,
                               calendar: Calendar) throws -> (wake: Date, sleep: Date)? {
        guard let wakeDate = calendar.date(bySettingHour: wake.hour, minute: wake.minute, second: 0, of: day),
              var sleepDate = calendar.date(bySettingHour: sleep.hour, minute: sleep.minute, second: 0, of: day)
        else { throw ReminderError.invalidTime }
        if sleep.minutesSinceMidnight < wake.minutesSinceMidnight {
            guard let next = calendar.date(byAdding: .day, value: 1, to: sleepDate) else { throw ReminderError.invalidTime }
            sleepDate = next
        }
        return (wakeDate, sleepDate)
    }

    private static func spread(_ n: Int, from start: Date, to end: Date) -> [Date] {
        guard n > 0, start < end else { return [] }
        let window = end.timeIntervalSince(start)
        return (1...n).map { start.addingTimeInterval(window * Double($0) / Double(n + 1)) }
    }
}
