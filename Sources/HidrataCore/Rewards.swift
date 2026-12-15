import Foundation

/// Numeros da gamificacao (recomendacao P8; mude aqui para ajustar o balanceamento).
public enum RewardRules {
    public static let pointsPerBottle = 10
    public static let goalBonus = 30
    /// Sequencia (dias seguidos batendo a meta) -> bonus unico ao atingir o marco.
    public static let streakMilestones: [Int: Int] = [3: 50, 7: 150, 15: 400, 30: 1000]
}

/// O que um clique rendeu (para a tela mostrar "+40 pontos", confete etc).
public struct RewardEvent: Equatable {
    public var pointsDelta: Int
    public var goalJustReached: Bool
    public var milestoneReached: Int?   // ex: 15 quando completou 15 dias seguidos
    public static let none = RewardEvent(pointsDelta: 0, goalJustReached: false, milestoneReached: nil)
}

/// Lancamentos do dia atual: tudo que foi pago hoje, para poder devolver ao desfazer.
struct DayLedger: Codable, Equatable {
    var dayStart: Date
    var bottlePoints: Int = 0
    var goalBonus: Int = 0
    var milestoneBonus: Int = 0
    var milestone: Int? = nil
    var goalCounted: Bool = false
}

struct GameState: Codable, Equatable {
    var balance: Int = 0
    /// Um instante por dia em que a meta foi batida (e nao desfeita). A sequencia e derivada daqui.
    var goalDays: [Date] = []
    var ledger: DayLedger? = nil
}

/// Pontos e sequencia. Reconcilia o que foi pago com o `DailyProgress` (fonte da verdade das garrafas):
/// `settle()` e idempotente, entao clicar, desfazer, abrir o app ou um crash no meio nao duplicam nem perdem pontos.
public final class RewardsEngine {
    private let progress: DailyProgress
    private let storage: KeyValueStorage
    private let calendar: Calendar
    private let now: () -> Date
    private let key = "hidrata.game"

    public init(progress: DailyProgress, storage: KeyValueStorage,
                calendar: Calendar = .current, now: @escaping () -> Date = Date.init) {
        self.progress = progress
        self.storage = storage
        self.calendar = calendar
        self.now = now
    }

    private func load() -> GameState { storage.load(GameState.self, key: key) ?? GameState() }

    public var balance: Int { max(load().balance, 0) }

    /// Dias seguidos ate hoje. Se hoje ainda nao bateu a meta, conta ate ontem (a sequencia
    /// so quebra quando um dia inteiro passa sem meta).
    public var streak: Int {
        let days = load().goalDays
        let today = calendar.startOfDay(for: now())
        var cursor = today
        if !contains(days, cursor) {
            guard let yesterday = calendar.date(byAdding: .day, value: -1, to: today) else { return 0 }
            cursor = yesterday
        }
        var count = 0
        while contains(days, cursor) {
            count += 1
            guard let prev = calendar.date(byAdding: .day, value: -1, to: cursor) else { break }
            cursor = prev
        }
        return count
    }

    /// Quantos dias a meta ja foi batida (para as conquistas).
    public var goalDaysTotal: Int { load().goalDays.count }

    /// Proximo marco de sequencia (ex: 15) e quantos dias faltam; nil se passou de todos.
    public var nextMilestone: (days: Int, remaining: Int)? {
        let s = streak
        guard let m = RewardRules.streakMilestones.keys.sorted().first(where: { $0 > s }) else { return nil }
        return (m, m - s)
    }

    private func contains(_ days: [Date], _ day: Date) -> Bool {
        days.contains { calendar.isDate($0, inSameDayAs: day) }
    }

    /// Registra uma garrafa no progresso e paga os pontos.
    @discardableResult
    public func addBottle() -> RewardEvent {
        progress.addBottle()
        return settle()
    }

    /// Desfaz uma garrafa e devolve os pontos dela (e o bonus de meta, se a meta deixou de estar batida).
    @discardableResult
    public func removeBottle() -> RewardEvent {
        progress.removeBottle()
        return settle()
    }

    /// Gasta pontos (usado pela loja). Falha sem alterar nada se nao houver saldo.
    func spend(_ amount: Int) -> Bool {
        guard amount >= 0 else { return false }
        var state = load()
        guard state.balance >= amount else { return false }
        state.balance -= amount
        storage.save(state, key: key)
        return true
    }

    /// Ajusta o que foi pago hoje ao estado atual do progresso.
    @discardableResult
    public func settle() -> RewardEvent {
        var state = load()
        let today = calendar.startOfDay(for: now())

        // Dia novo (ou primeiro uso): lancamentos zerados. Os pontos de dias passados ja estao no saldo.
        var ledger = state.ledger.flatMap { calendar.isDate($0.dayStart, inSameDayAs: today) ? $0 : nil }
            ?? DayLedger(dayStart: today)

        var delta = 0
        var event = RewardEvent.none

        let bottleTarget = progress.bottles * RewardRules.pointsPerBottle
        delta += bottleTarget - ledger.bottlePoints
        ledger.bottlePoints = bottleTarget

        if progress.goalReached && !ledger.goalCounted {
            ledger.goalCounted = true
            ledger.goalBonus = RewardRules.goalBonus
            if !contains(state.goalDays, today) { state.goalDays.append(today) }
            delta += ledger.goalBonus
            event.goalJustReached = true
            state.ledger = ledger          // streak() le o estado salvo
            storage.save(state, key: key)
            let s = streak
            if let bonus = RewardRules.streakMilestones[s] {
                ledger.milestone = s
                ledger.milestoneBonus = bonus
                delta += bonus
                event.milestoneReached = s
            }
        } else if !progress.goalReached && ledger.goalCounted {
            // Desfez abaixo da meta: perde o bonus de meta, o de marco e o dia na sequencia.
            delta -= ledger.goalBonus + ledger.milestoneBonus
            state.goalDays.removeAll { calendar.isDate($0, inSameDayAs: today) }
            ledger.goalCounted = false
            ledger.goalBonus = 0
            ledger.milestoneBonus = 0
            ledger.milestone = nil
        }

        // Saldo nunca negativo (ex: ganhou, gastou na loja e desfez: perde so o que ainda tem).
        state.balance = max(state.balance + delta, 0)
        state.ledger = ledger
        storage.save(state, key: key)
        event.pointsDelta = delta
        return event
    }
}
