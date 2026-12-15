import Foundation

public struct TimeOfDay: Equatable {
    public let hour: Int
    public let minute: Int
    public init(hour: Int, minute: Int) { self.hour = hour; self.minute = minute }
    var isValid: Bool { (0..<24).contains(hour) && (0..<60).contains(minute) }
}

public enum ReminderError: Error, Equatable {
    case invalidTime
    case sleepNotAfterWake
}

public enum ReminderScheduler {
    /// Distribui `bottlesRemaining` lembretes igualmente entre max(agora, acordar) e dormir
    /// (mesmo dia). Sem garrafas faltando, ou sem janela restante, devolve [].
    public static func times(wake: TimeOfDay, sleep: TimeOfDay, bottlesRemaining: Int,
                             now: Date, calendar: Calendar = .current) throws -> [Date] {
        guard wake.isValid, sleep.isValid else { throw ReminderError.invalidTime }
        guard let wakeDate = calendar.date(bySettingHour: wake.hour, minute: wake.minute, second: 0, of: now),
              let sleepDate = calendar.date(bySettingHour: sleep.hour, minute: sleep.minute, second: 0, of: now)
        else { throw ReminderError.invalidTime }
        guard sleepDate > wakeDate else { throw ReminderError.sleepNotAfterWake }
        guard bottlesRemaining > 0 else { return [] }

        let start = max(now, wakeDate)
        guard start < sleepDate else { return [] }
        let window = sleepDate.timeIntervalSince(start)
        let n = bottlesRemaining
        return (1...n).map { start.addingTimeInterval(window * Double($0) / Double(n + 1)) }
    }
}
