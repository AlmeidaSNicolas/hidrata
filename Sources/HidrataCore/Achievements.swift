import Foundation

/// O que cada conquista mede.
public enum AchievementMetric: String, Equatable {
    case bottles, goalDays, bestStreak, totalMl, habitsOwned, bestHabitStreak, shopItems
}

public struct AchievementDef: Equatable, Identifiable {
    public let id: String
    public let name: String
    public let detail: String
    public let symbol: String       // nome de SF Symbol
    public let metric: AchievementMetric
    public let target: Int
}

/// Numeros que as conquistas leem (montados pelo app a partir do historico, jogo, habitos e loja).
public struct AchievementStats: Equatable {
    public var bottles = 0
    public var goalDays = 0
    public var bestStreak = 0
    public var totalMl = 0
    public var habitsOwned = 0
    public var bestHabitStreak = 0
    public var shopItems = 0
    public init() {}

    func value(for metric: AchievementMetric) -> Int {
        switch metric {
        case .bottles: return bottles
        case .goalDays: return goalDays
        case .bestStreak: return bestStreak
        case .totalMl: return totalMl
        case .habitsOwned: return habitsOwned
        case .bestHabitStreak: return bestHabitStreak
        case .shopItems: return shopItems
        }
    }
}

public struct Achievement: Equatable, Identifiable {
    public let def: AchievementDef
    public let value: Int
    public var id: String { def.id }
    public var unlocked: Bool { value >= def.target }
    /// 0...1
    public var progress: Double { min(Double(value) / Double(max(def.target, 1)), 1) }

    /// "3 de 7 dias", "1,5 de 10 L"... para conquistas ainda bloqueadas.
    public var progressText: String {
        let have = min(value, def.target)
        switch def.metric {
        case .totalMl: return "\(AchievementCatalog.litersNumber(have)) de \(AchievementCatalog.liters(def.target))"
        case .bottles: return "\(have) de \(def.target) \(def.target == 1 ? "garrafa" : "garrafas")"
        case .goalDays, .bestStreak, .bestHabitStreak: return "\(have) de \(def.target) \(def.target == 1 ? "dia" : "dias")"
        case .habitsOwned: return "\(have) de \(def.target) \(def.target == 1 ? "hábito" : "hábitos")"
        case .shopItems: return "\(have) de \(def.target) \(def.target == 1 ? "item" : "itens")"
        }
    }
}

public enum AchievementCatalog {
    public static let items: [AchievementDef] = [
        AchievementDef(id: "first_bottle", name: "Primeiro gole", detail: "Registre sua primeira garrafa.", symbol: "drop.fill", metric: .bottles, target: 1),
        AchievementDef(id: "first_goal", name: "Meta batida", detail: "Bata a meta de água de um dia.", symbol: "checkmark.seal.fill", metric: .goalDays, target: 1),
        AchievementDef(id: "streak_3", name: "Pegando o ritmo", detail: "3 dias seguidos batendo a meta.", symbol: "flame.fill", metric: .bestStreak, target: 3),
        AchievementDef(id: "streak_7", name: "Uma semana", detail: "7 dias seguidos batendo a meta.", symbol: "flame.fill", metric: .bestStreak, target: 7),
        AchievementDef(id: "streak_15", name: "Quinzena", detail: "15 dias seguidos batendo a meta.", symbol: "flame.fill", metric: .bestStreak, target: 15),
        AchievementDef(id: "streak_30", name: "Um mês inteiro", detail: "30 dias seguidos batendo a meta.", symbol: "trophy.fill", metric: .bestStreak, target: 30),
        AchievementDef(id: "liters_10", name: "10 litros", detail: "Beba 10 litros no total.", symbol: "humidity.fill", metric: .totalMl, target: 10_000),
        AchievementDef(id: "liters_50", name: "50 litros", detail: "Beba 50 litros no total.", symbol: "humidity.fill", metric: .totalMl, target: 50_000),
        AchievementDef(id: "liters_100", name: "100 litros", detail: "Beba 100 litros no total.", symbol: "water.waves", metric: .totalMl, target: 100_000),
        AchievementDef(id: "habit_first", name: "Novo hábito", detail: "Compre seu primeiro hábito.", symbol: "checkmark.circle.fill", metric: .habitsOwned, target: 1),
        AchievementDef(id: "habit_three", name: "Rotina cheia", detail: "Tenha 3 hábitos ao mesmo tempo.", symbol: "list.bullet.rectangle.fill", metric: .habitsOwned, target: 3),
        AchievementDef(id: "habit_week", name: "Hábito de uma semana", detail: "Marque um hábito por 7 dias seguidos.", symbol: "calendar", metric: .bestHabitStreak, target: 7),
        AchievementDef(id: "shop_first", name: "Primeira compra", detail: "Compre um item na loja.", symbol: "bag.fill", metric: .shopItems, target: 1),
        AchievementDef(id: "shop_all", name: "Colecionador", detail: "Tenha todos os itens da loja.", symbol: "crown.fill", metric: .shopItems, target: 6),
    ]

    public static func evaluate(_ stats: AchievementStats, catalog: [AchievementDef] = items) -> [Achievement] {
        catalog.map { Achievement(def: $0, value: stats.value(for: $0.metric)) }
    }

    /// 1500 -> "1,5 L"; 10000 -> "10 L". Sem NumberFormatter para nao depender do idioma do aparelho.
    static func liters(_ ml: Int) -> String { litersNumber(ml) + " L" }

    static func litersNumber(_ ml: Int) -> String {
        let tenths = (ml + 50) / 100
        let whole = tenths / 10, dec = tenths % 10
        return dec == 0 ? "\(whole)" : "\(whole),\(dec)"
    }
}
