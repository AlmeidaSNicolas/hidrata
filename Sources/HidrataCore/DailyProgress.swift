import Foundation

struct StoredDay: Codable, Equatable {
    var dayStart: Date
    var bottles: Int
}

/// Progresso do dia. Zera sozinho quando o dia (no calendario injetado) muda.
public final class DailyProgress {
    private let storage: KeyValueStorage
    private let calendar: Calendar
    private let now: () -> Date
    private let key = "hidrata.dailyProgress"

    public let bottleMl: Int
    public let goalMl: Int

    public init(bottleMl: Int, goalMl: Int, storage: KeyValueStorage,
                calendar: Calendar = .current, now: @escaping () -> Date = Date.init) {
        self.bottleMl = max(bottleMl, 1)
        self.goalMl = max(goalMl, 1)
        self.storage = storage
        self.calendar = calendar
        self.now = now
    }

    private func current() -> StoredDay {
        let today = calendar.startOfDay(for: now())
        if let saved = storage.load(StoredDay.self, key: key),
           calendar.isDate(saved.dayStart, inSameDayAs: today) {
            return saved
        }
        return StoredDay(dayStart: today, bottles: 0)
    }

    public var bottles: Int { current().bottles }
    public var consumedMl: Int { bottles * bottleMl }
    public var percent: Double { min(Double(consumedMl) / Double(goalMl), 1.0) }
    public var goalReached: Bool { consumedMl >= goalMl }

    /// Garrafas que faltam (arredondado para cima), 0 se bateu a meta.
    public var bottlesRemaining: Int {
        let missing = goalMl - consumedMl
        return missing <= 0 ? 0 : (missing + bottleMl - 1) / bottleMl
    }

    public func addBottle() {
        var day = current()
        day.bottles += 1
        storage.save(day, key: key)
    }

    /// Desfazer clique errado; nunca fica negativo.
    public func removeBottle() {
        var day = current()
        day.bottles = max(day.bottles - 1, 0)
        storage.save(day, key: key)
    }
}
