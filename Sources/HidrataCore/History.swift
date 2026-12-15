import Foundation

/// Um dia no historico: quantas garrafas, de que tamanho e qual era a meta naquele dia.
public struct DayRecord: Codable, Equatable, Identifiable {
    public var day: Date          // inicio do dia
    public var bottles: Int
    public var bottleMl: Int
    public var goalMl: Int

    public var id: Date { day }
    public var consumedMl: Int { bottles * bottleMl }
    public var goalReached: Bool { goalMl > 0 && consumedMl >= goalMl }
    /// 0...1 (limitado a 1), 0 se nao havia meta.
    public var percent: Double { goalMl > 0 ? min(Double(consumedMl) / Double(goalMl), 1) : 0 }
}

public struct HistoryStats: Equatable {
    public var totalMl = 0
    public var totalBottles = 0
    public var activeDays = 0       // dias com pelo menos uma garrafa
    public var daysGoalReached = 0
    public var bestDayMl = 0
    public init() {}
    /// Media dos dias em que bebeu (dia sem registro nao puxa a media para baixo).
    public var averageMl: Int { activeDays == 0 ? 0 : totalMl / activeDays }
}

struct HistoryData: Codable, Equatable {
    var records: [DayRecord] = []
}

/// Historico por dia, alimentado pelo app a cada atualizacao (`record`). Guarda so os dias com garrafas;
/// dias sem registro aparecem como vazios em `lastDays`. O historico comeca quando esta versao e instalada.
public final class HistoryStore {
    private let storage: KeyValueStorage
    private let calendar: Calendar
    private let now: () -> Date
    private let key = "hidrata.history"
    static let maxRecords = 400

    public init(storage: KeyValueStorage, calendar: Calendar = .current, now: @escaping () -> Date = Date.init) {
        self.storage = storage
        self.calendar = calendar
        self.now = now
    }

    private func load() -> HistoryData { storage.load(HistoryData.self, key: key) ?? HistoryData() }

    /// Grava (ou atualiza) o dia de hoje. Nao cria registro vazio; se o dia ja existe e voltou a zero
    /// (desfez tudo), o registro e removido.
    public func record(bottles: Int, bottleMl: Int, goalMl: Int) {
        var data = load()
        let today = calendar.startOfDay(for: now())
        let index = data.records.firstIndex { calendar.isDate($0.day, inSameDayAs: today) }
        if bottles <= 0 {
            guard let i = index else { return }
            data.records.remove(at: i)
        } else {
            let rec = DayRecord(day: today, bottles: bottles, bottleMl: bottleMl, goalMl: goalMl)
            if let i = index { data.records[i] = rec } else { data.records.append(rec) }
            data.records = Array(data.records.sorted { $0.day < $1.day }.suffix(Self.maxRecords))
        }
        storage.save(data, key: key)
    }

    /// Soma uma garrafa a um dia que ja passou (toque no widget que o app so soube depois). Nao mexe em pontos
    /// nem em sequencia: so o historico.
    public func addPastBottle(on date: Date, bottleMl: Int, goalMl: Int) {
        var data = load()
        let day = calendar.startOfDay(for: date)
        if let i = data.records.firstIndex(where: { calendar.isDate($0.day, inSameDayAs: day) }) {
            data.records[i].bottles += 1
        } else {
            data.records.append(DayRecord(day: day, bottles: 1, bottleMl: bottleMl, goalMl: goalMl))
            data.records = Array(data.records.sorted { $0.day < $1.day }.suffix(Self.maxRecords))
        }
        storage.save(data, key: key)
    }

    public var records: [DayRecord] { load().records.sorted { $0.day < $1.day } }

    /// Os ultimos `n` dias, do mais antigo ate hoje, com dias vazios preenchidos (garrafas 0,
    /// meta e garrafa do registro mais recente conhecido).
    public func lastDays(_ n: Int) -> [DayRecord] {
        let all = records
        let today = calendar.startOfDay(for: now())
        let latest = all.last
        return (0..<max(n, 0)).reversed().compactMap { back in
            guard let d = calendar.date(byAdding: .day, value: -back, to: today) else { return nil }
            if let r = all.first(where: { calendar.isDate($0.day, inSameDayAs: d) }) { return r }
            return DayRecord(day: d, bottles: 0, bottleMl: latest?.bottleMl ?? 1, goalMl: latest?.goalMl ?? 0)
        }
    }

    public var stats: HistoryStats {
        var s = HistoryStats()
        for r in load().records where r.bottles > 0 {
            s.totalMl += r.consumedMl
            s.totalBottles += r.bottles
            s.activeDays += 1
            if r.goalReached { s.daysGoalReached += 1 }
            s.bestDayMl = max(s.bestDayMl, r.consumedMl)
        }
        return s
    }
}
