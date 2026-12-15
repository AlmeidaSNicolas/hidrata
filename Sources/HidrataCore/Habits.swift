import Foundation

/// Um habito que a pessoa pode comprar na loja de habitos e marcar todo dia.
public struct HabitItem: Equatable, Identifiable {
    public let id: String
    public let name: String
    /// Nome de um SF Symbol (a UI decide como desenhar; o nucleo so guarda o texto).
    public let symbol: String
    public let price: Int
    /// Dias seguidos batendo a meta de agua necessarios para liberar a compra.
    public let requiredStreak: Int
}

public enum HabitCatalog {
    public static let items: [HabitItem] = [
        HabitItem(id: "habit_study", name: "Estudar", symbol: "book.fill", price: 300, requiredStreak: 15),
        HabitItem(id: "habit_run", name: "Correr", symbol: "figure.run", price: 300, requiredStreak: 15),
        HabitItem(id: "habit_gym", name: "Academia", symbol: "dumbbell.fill", price: 400, requiredStreak: 15),
        HabitItem(id: "habit_read", name: "Ler", symbol: "text.book.closed.fill", price: 500, requiredStreak: 30),
        HabitItem(id: "habit_meditate", name: "Meditar", symbol: "figure.mind.and.body", price: 500, requiredStreak: 30),
        HabitItem(id: "habit_sleep", name: "Dormir cedo", symbol: "moon.zzz.fill", price: 600, requiredStreak: 30),
    ]
    public static func item(id: String) -> HabitItem? { items.first { $0.id == id } }
}

public enum HabitError: Error, Equatable {
    case unknownHabit
    case notOwned
    case alreadyOwned
    case locked(requiredStreak: Int, currentStreak: Int)
    case insufficientPoints
}

public enum HabitState: Equatable {
    case locked(daysLeft: Int)   // faltam N dias de sequencia de agua
    case forSale
    case owned
}

struct HabitsData: Codable, Equatable {
    var owned: [String] = []
    /// Maior sequencia de agua ja alcancada: o desbloqueio nao some se a sequencia quebrar depois.
    var bestWaterStreak: Int = 0
    /// Maior sequencia de um habito (opcional: dados salvos antes desse campo continuam abrindo).
    var bestHabitStreak: Int? = nil
    /// Por habito, um instante por dia marcado (inicio do dia).
    var checks: [String: [Date]] = [:]
}

/// Habitos: compra com os pontos do `RewardsEngine` (liberada por sequencia de agua) e
/// um check por dia, com sequencia propria. O check e sim/nao (diferente da agua, que conta garrafas)
/// e nao rende pontos: a economia continua girando em torno da agua.
public final class HabitsEngine {
    private let engine: RewardsEngine
    private let storage: KeyValueStorage
    private let calendar: Calendar
    private let now: () -> Date
    private let key = "hidrata.habits"
    public let catalog: [HabitItem]

    public init(engine: RewardsEngine, storage: KeyValueStorage, catalog: [HabitItem] = HabitCatalog.items,
                calendar: Calendar = .current, now: @escaping () -> Date = Date.init) {
        self.engine = engine
        self.storage = storage
        self.catalog = catalog
        self.calendar = calendar
        self.now = now
    }

    private func load() -> HabitsData { storage.load(HabitsData.self, key: key) ?? HabitsData() }
    private func save(_ data: HabitsData) { storage.save(data, key: key) }

    // MARK: desbloqueio e compra

    /// Guarda a maior sequencia de agua (chame ao abrir o app e depois de cada garrafa).
    public func syncUnlocks() {
        var data = load()
        var changed = false
        let s = engine.streak
        if s > data.bestWaterStreak { data.bestWaterStreak = s; changed = true }
        let h = currentBestHabitStreak(data)
        if h > (data.bestHabitStreak ?? 0) { data.bestHabitStreak = h; changed = true }
        if changed { save(data) }
    }

    /// Maior sequencia de agua ja alcancada (ou a atual, se for maior).
    public var bestWaterStreak: Int { unlockedStreak(load()) }

    /// Maior sequencia ja alcancada em qualquer habito.
    public var bestHabitStreak: Int {
        let data = load()
        return max(data.bestHabitStreak ?? 0, currentBestHabitStreak(data))
    }

    private func currentBestHabitStreak(_ data: HabitsData) -> Int {
        data.owned.map { streak(for: $0) }.max() ?? 0
    }

    private func unlockedStreak(_ data: HabitsData) -> Int { max(data.bestWaterStreak, engine.streak) }

    public func state(of item: HabitItem) -> HabitState {
        let data = load()
        if data.owned.contains(item.id) { return .owned }
        let have = unlockedStreak(data)
        return have >= item.requiredStreak ? .forSale : .locked(daysLeft: item.requiredStreak - have)
    }

    public var owned: [HabitItem] {
        let ids = load().owned
        return catalog.filter { ids.contains($0.id) }
    }

    public func buy(_ id: String) throws {
        guard let item = catalog.first(where: { $0.id == id }) else { throw HabitError.unknownHabit }
        var data = load()
        guard !data.owned.contains(id) else { throw HabitError.alreadyOwned }
        let have = unlockedStreak(data)
        guard have >= item.requiredStreak else {
            throw HabitError.locked(requiredStreak: item.requiredStreak, currentStreak: have)
        }
        guard engine.spend(item.price) else { throw HabitError.insufficientPoints }
        data.bestWaterStreak = max(data.bestWaterStreak, have)
        data.owned.append(id)
        save(data)
    }

    // MARK: check diario

    private func days(_ id: String, _ data: HabitsData) -> [Date] { data.checks[id] ?? [] }

    public func isChecked(_ id: String) -> Bool {
        let today = now()
        return days(id, load()).contains { calendar.isDate($0, inSameDayAs: today) }
    }

    /// Marca ou desmarca o habito de hoje. Devolve se ficou marcado.
    @discardableResult
    public func toggleCheck(_ id: String) throws -> Bool {
        guard catalog.contains(where: { $0.id == id }) else { throw HabitError.unknownHabit }
        var data = load()
        guard data.owned.contains(id) else { throw HabitError.notOwned }
        let today = now()
        var list = days(id, data)
        if let i = list.firstIndex(where: { calendar.isDate($0, inSameDayAs: today) }) {
            list.remove(at: i)
            data.checks[id] = list
            save(data)
            return false
        }
        list.append(calendar.startOfDay(for: today))
        // guarda no maximo um ano de historico
        data.checks[id] = Array(list.sorted().suffix(366))
        save(data)
        syncUnlocks()   // guarda a maior sequencia de habito
        return true
    }

    /// Dias seguidos com o habito marcado. Se hoje ainda nao marcou, conta ate ontem.
    public func streak(for id: String) -> Int {
        let list = days(id, load())
        func has(_ d: Date) -> Bool { list.contains { calendar.isDate($0, inSameDayAs: d) } }
        var cursor = now()
        if !has(cursor) {
            guard let y = calendar.date(byAdding: .day, value: -1, to: cursor) else { return 0 }
            cursor = y
        }
        var count = 0
        while has(cursor) {
            count += 1
            guard let prev = calendar.date(byAdding: .day, value: -1, to: cursor) else { break }
            cursor = prev
        }
        return count
    }

    public func totalChecks(for id: String) -> Int { days(id, load()).count }

    /// Ultimos `count` dias (do mais antigo ate hoje) e se o habito foi feito em cada um.
    public func recentDays(for id: String, count: Int = 7) -> [(date: Date, done: Bool)] {
        let list = days(id, load())
        let today = now()
        return (0..<max(count, 0)).reversed().compactMap { back in
            guard let d = calendar.date(byAdding: .day, value: -back, to: today) else { return nil }
            return (d, list.contains { calendar.isDate($0, inSameDayAs: d) })
        }
    }
}
