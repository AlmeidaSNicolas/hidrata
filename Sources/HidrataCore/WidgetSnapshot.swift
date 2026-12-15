import Foundation

/// Resumo do dia que o app grava para os widgets lerem (a extensao do widget e outro processo e nao ve os
/// dados do app). So tem o necessario para desenhar; a conta de pontos e habitos continua no app.
public struct WidgetSnapshot: Codable, Equatable {
    /// Sufixo do grupo de Keychain compartilhado entre o app e a extensao do widget (o prefixo do time vem do sistema).
    public static let keychainGroupSuffix = "dev.almeidasnicolas.hidrata.shared"
    public static let key = "hidrata.widget"

    public var day: Date          // dia a que `bottles` se refere
    public var goalMl: Int
    public var bottleMl: Int
    public var bottles: Int
    public var streak: Int
    public var name: String

    public init(day: Date, goalMl: Int, bottleMl: Int, bottles: Int, streak: Int, name: String) {
        self.day = day
        self.goalMl = max(goalMl, 1)
        self.bottleMl = max(bottleMl, 1)
        self.bottles = max(bottles, 0)
        self.streak = max(streak, 0)
        self.name = name
    }

    /// Garrafas contadas em `date`: se o resumo e de outro dia (o app nao foi aberto desde a virada), zero.
    public func bottles(on date: Date, calendar: Calendar = .current) -> Int {
        calendar.isDate(day, inSameDayAs: date) ? bottles : 0
    }
    public func consumedMl(on date: Date, calendar: Calendar = .current) -> Int {
        bottles(on: date, calendar: calendar) * bottleMl
    }
    /// 0...1
    public func percent(on date: Date, calendar: Calendar = .current) -> Double {
        min(Double(consumedMl(on: date, calendar: calendar)) / Double(goalMl), 1)
    }
    public func goalReached(on date: Date, calendar: Calendar = .current) -> Bool {
        consumedMl(on: date, calendar: calendar) >= goalMl
    }
    public func bottlesRemaining(on date: Date, calendar: Calendar = .current) -> Int {
        let missing = goalMl - consumedMl(on: date, calendar: calendar)
        return missing <= 0 ? 0 : (missing + bottleMl - 1) / bottleMl
    }
    /// Sequencia a mostrar: vale se o resumo e de hoje ou de ontem (a sequencia do app conta ate ontem
    /// enquanto hoje nao bate a meta); de 2 dias atras ou mais, um dia inteiro passou sem o app abrir e ela quebrou.
    public func streak(on date: Date, calendar: Calendar = .current) -> Int {
        let today = calendar.startOfDay(for: date)
        let saved = calendar.startOfDay(for: day)
        guard let gap = calendar.dateComponents([.day], from: saved, to: today).day else { return 0 }
        return (0...1).contains(gap) ? streak : 0
    }

    /// O resumo com as garrafas que foram tocadas no widget e o app ainda nao lancou (ver `PendingBottles`).
    /// So conta os toques de `date`; se o resumo e de outro dia, o dia de hoje comeca dos toques.
    public func applying(pending taps: [Date], on date: Date, calendar: Calendar = .current) -> WidgetSnapshot {
        let todays = taps.filter { calendar.isDate($0, inSameDayAs: date) }.count
        guard todays > 0 else { return self }
        return WidgetSnapshot(day: calendar.startOfDay(for: date), goalMl: goalMl, bottleMl: bottleMl,
                              bottles: bottles(on: date, calendar: calendar) + todays,
                              streak: streak(on: date, calendar: calendar), name: name)
    }

    /// 1500 -> "1,5"; 2750 -> "2,75"; 3000 -> "3" (virgula, como no resto do app).
    public static func litersText(_ ml: Int) -> String {
        var text = String(format: "%.2f", Double(ml) / 1000)
        while text.hasSuffix("0") { text.removeLast() }
        if text.hasSuffix(".") { text.removeLast() }
        if text.isEmpty { text = "0" }
        return text.replacingOccurrences(of: ".", with: ",")
    }

    /// Exemplo para a galeria de widgets e para previas.
    public static func sample(day: Date = Date()) -> WidgetSnapshot {
        WidgetSnapshot(day: day, goalMl: 2750, bottleMl: 500, bottles: 3, streak: 5, name: "Nicolas")
    }

    // MARK: guardar e ler

    public func save(to storage: KeyValueStorage) { storage.save(self, key: Self.key) }
    public static func load(from storage: KeyValueStorage) -> WidgetSnapshot? {
        storage.load(WidgetSnapshot.self, key: key)
    }
}

/// Fila de garrafas tocadas no widget. O widget so consegue escrever aqui (o armazenamento principal e do app);
/// o app le a fila ao abrir, lanca cada garrafa de verdade (pontos, meta, historico) e tira da fila o que consumiu.
public struct PendingBottles: Codable, Equatable {
    public static let key = "hidrata.widgetPending"
    public static let maxTaps = 200
    public var taps: [Date] = []

    public init() {}

    public static func load(from storage: KeyValueStorage) -> PendingBottles {
        storage.load(PendingBottles.self, key: key) ?? PendingBottles()
    }

    public static func append(_ date: Date, to storage: KeyValueStorage) {
        var p = load(from: storage)
        p.taps.append(date)
        p.taps = Array(p.taps.suffix(maxTaps))
        storage.save(p, key: key)
    }

    /// Tira da fila as `count` garrafas mais antigas (as que o app acabou de lancar). Toques que chegaram
    /// no meio tempo ficam para a proxima vez.
    public static func remove(first count: Int, from storage: KeyValueStorage) {
        var p = load(from: storage)
        p.taps.removeFirst(min(max(count, 0), p.taps.count))
        storage.save(p, key: key)
    }
}
