import Foundation
import HidrataCore
#if canImport(WidgetKit)
import WidgetKit
#endif

/// Liga a logica pura (HidrataCore) as telas.
final class AppModel: ObservableObject {
    @Published private(set) var profile: Profile?
    @Published private(set) var goalMl: Int = 0
    @Published private(set) var bottles: Int = 0
    @Published private(set) var balance: Int = 0
    @Published private(set) var streak: Int = 0
    @Published private(set) var skinId = ShopCatalog.defaultSkinId
    @Published private(set) var themeId = ShopCatalog.defaultThemeId
    /// Ultimo resultado de um clique (para o aviso "+40 pontos" na tela).
    @Published private(set) var lastEvent: RewardEvent?

    /// Muda a cada acao de habito, para as telas se atualizarem (o estado fica no HidrataCore).
    @Published private(set) var revision = 0

    var wake: TimeOfDay { profile?.wake ?? Profile.defaultWake }
    var sleep: TimeOfDay { profile?.sleep ?? Profile.defaultSleep }

    private let storage: KeyValueStorage
    /// Onde ficam o resumo do widget e a fila de toques (Keychain compartilhado no app; em memoria nos testes).
    private let widgetStore: KeyValueStorage
    private let calculator: GoalCalculator
    private var progress: DailyProgress?
    private(set) var engine: RewardsEngine?
    private(set) var shop: Shop?
    private var habits: HabitsEngine?
    private var history: HistoryStore?
    private let profileKey = "hidrata.profile"

    init(storage: KeyValueStorage = UserDefaultsStorage(),
         widgetStore: KeyValueStorage = KeychainStorage(),
         calculator: GoalCalculator = WeightBasedGoalCalculator()) {
        self.storage = storage
        self.widgetStore = widgetStore
        self.calculator = calculator
        if let saved = storage.load(Profile.self, key: profileKey) { apply(saved) }
    }

    private func apply(_ profile: Profile) {
        self.profile = profile
        goalMl = calculator.dailyGoalMl(heightMeters: profile.heightMeters, weightKg: nil)
        let p = DailyProgress(bottleMl: profile.bottleMl, goalMl: goalMl, storage: storage)
        let e = RewardsEngine(progress: p, storage: storage)
        progress = p
        engine = e
        shop = Shop(engine: e, storage: storage)
        habits = HabitsEngine(engine: e, storage: storage)
        history = HistoryStore(storage: storage)
        refresh()
    }

    /// Chame ao abrir o app / voltar ao primeiro plano (pega a virada do dia).
    func refresh() {
        consumeWidgetTaps()
        engine?.settle()   // reconcilia pontos com as garrafas (virada de dia, meta alterada)
        habits?.syncUnlocks()
        bottles = progress?.bottles ?? 0
        if let p = profile { history?.record(bottles: bottles, bottleMl: p.bottleMl, goalMl: goalMl) }
        publishWidgetSnapshot()
        revision &+= 1
        publishGameState()
        rescheduleReminders()
    }

    /// Retorna nil se ok, ou o erro de validacao.
    func saveProfile(name: String, height: String, bottle: String,
                     wake: TimeOfDay, sleep: TimeOfDay) -> ProfileError? {
        do {
            let p = try ProfileValidator.validate(name: name, heightText: height, bottleText: bottle,
                                                  wake: wake, sleep: sleep)
            storage.save(p, key: profileKey)
            apply(p)
            return nil
        } catch {
            return error as? ProfileError
        }
    }

    /// Meta que o perfil teria com essa altura (para o cartao da tela de configuracao).
    /// nil se o texto nao for uma altura valida.
    func previewGoalMl(heightText: String) -> Int? {
        guard let h = ProfileValidator.parseDecimal(heightText),
              ProfileValidator.heightRange.contains(h) else { return nil }
        return calculator.dailyGoalMl(heightMeters: h, weightKg: nil)
    }

    func drinkBottle() {
        lastEvent = engine?.addBottle()
        Haptics.tap()
        if lastEvent?.goalJustReached == true { Haptics.success() }
        refresh()
    }

    func undoBottle() {
        lastEvent = engine?.removeBottle()
        refresh()
    }

    /// Retorna nil se ok, ou o motivo da falha.
    func buy(_ id: String) -> ShopError? {
        do { try shop?.buy(id) } catch { return error as? ShopError }
        refresh()
        return nil
    }

    func equip(_ id: String) -> ShopError? {
        do { try shop?.equip(id) } catch { return error as? ShopError }
        refresh()
        return nil
    }

    // MARK: habitos

    var ownedHabits: [HabitItem] { _ = revision; return habits?.owned ?? [] }
    var habitCatalog: [HabitItem] { HabitCatalog.items }

    func habitState(of item: HabitItem) -> HabitState {
        _ = revision
        return habits?.state(of: item) ?? .locked(daysLeft: item.requiredStreak)
    }
    func isChecked(_ id: String) -> Bool { _ = revision; return habits?.isChecked(id) ?? false }
    func habitStreak(_ id: String) -> Int { _ = revision; return habits?.streak(for: id) ?? 0 }
    func habitRecent(_ id: String) -> [(date: Date, done: Bool)] {
        _ = revision
        return habits?.recentDays(for: id) ?? []
    }

    /// Retorna nil se ok, ou o motivo da falha.
    func buyHabit(_ id: String) -> HabitError? {
        do { try habits?.buy(id) } catch { return error as? HabitError }
        refresh()
        return nil
    }

    func toggleHabit(_ id: String) {
        guard let checked = try? habits?.toggleCheck(id) else { return }
        if checked { Haptics.success() } else { Haptics.tap() }
        revision &+= 1
    }

    // MARK: historico e conquistas

    func historyDays(_ count: Int) -> [DayRecord] { _ = revision; return history?.lastDays(count) ?? [] }
    var historyStats: HistoryStats { _ = revision; return history?.stats ?? HistoryStats() }

    var achievements: [Achievement] {
        _ = revision
        var s = AchievementStats()
        let h = historyStats
        s.bottles = h.totalBottles
        s.totalMl = h.totalMl
        s.goalDays = engine?.goalDaysTotal ?? 0
        s.bestStreak = habits?.bestWaterStreak ?? 0
        s.habitsOwned = habits?.owned.count ?? 0
        s.bestHabitStreak = habits?.bestHabitStreak ?? 0
        s.shopItems = shop?.paidOwnedCount ?? 0
        return AchievementCatalog.evaluate(s)
    }

    func state(of item: ShopItem) -> ItemState { shop?.state(of: item) ?? .forSale }

    private func publishGameState() {
        balance = engine?.balance ?? 0
        streak = engine?.streak ?? 0
        skinId = shop?.equippedId(for: .skin) ?? ShopCatalog.defaultSkinId
        themeId = shop?.equippedId(for: .theme) ?? ShopCatalog.defaultThemeId
    }

    /// Lanca de verdade as garrafas tocadas no widget: as de hoje entram no progresso (com pontos e meta);
    /// as de dias que ja passaram so entram no historico. Depois tira da fila o que foi lancado.
    private func consumeWidgetTaps() {
        guard let p = profile, engine != nil else { return }
        let taps = PendingBottles.load(from: widgetStore).taps.sorted()
        guard !taps.isEmpty else { return }
        let calendar = Calendar.current, now = Date()
        for tap in taps {
            if calendar.isDate(tap, inSameDayAs: now) {
                engine?.addBottle()
            } else {
                history?.addPastBottle(on: tap, bottleMl: p.bottleMl, goalMl: goalMl)
            }
        }
        PendingBottles.remove(first: taps.count, from: widgetStore)
    }

    /// Grava o resumo do dia no grupo compartilhado e pede para os widgets se atualizarem.
    private func publishWidgetSnapshot() {
        guard let p = profile else { return }
        let snap = WidgetSnapshot(day: Calendar.current.startOfDay(for: Date()), goalMl: goalMl, bottleMl: p.bottleMl,
                                  bottles: bottles, streak: engine?.streak ?? 0, name: p.name)
        snap.save(to: widgetStore)
        #if canImport(WidgetKit)
        WidgetCenter.shared.reloadAllTimelines()
        #endif
    }

    func resetProfile() { profile = nil }

    /// Lembretes que ainda vao tocar hoje (mesma conta que agenda as notificacoes). Vazio se a meta foi batida
    /// ou se ja passou da hora de dormir.
    var todayReminders: [Date] {
        (try? ReminderScheduler.times(wake: wake, sleep: sleep, bottlesRemaining: bottlesRemaining, now: clockNow)) ?? []
    }

    /// "Agora" do cartao de lembretes. Em Debug, `-HidrataTestNowHour 23` finge que sao 23:00 (so para capturas de tela).
    private var clockNow: Date {
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        if let i = args.firstIndex(of: "-HidrataTestNowHour"), i + 1 < args.count, let h = Int(args[i + 1]),
           let fake = Calendar.current.date(bySettingHour: h, minute: 0, second: 0, of: Date()) { return fake }
        #endif
        return Date()
    }

    var consumedMl: Int { progress?.consumedMl ?? 0 }
    var percent: Double { progress?.percent ?? 0 }
    var goalReached: Bool { progress?.goalReached ?? false }
    var bottlesRemaining: Int { progress?.bottlesRemaining ?? 0 }

    private func rescheduleReminders() {
        // Hoje (o que falta) mais os proximos dias com a meta cheia: o app lembra mesmo sem ser aberto.
        let perDay = goalMl > 0 ? Int((Double(goalMl) / Double(max(profile?.bottleMl ?? 1, 1))).rounded(.up)) : 0
        var times = (try? ReminderScheduler.upcoming(wake: wake, sleep: sleep,
                                                     bottlesRemainingToday: bottlesRemaining,
                                                     bottlesPerDay: perDay, now: Date())) ?? []
        #if DEBUG
        // So para o teste de alarme de ponta a ponta: um lembrete extra daqui a N segundos.
        if let i = ProcessInfo.processInfo.arguments.firstIndex(of: "-HidrataTestReminderIn"),
           i + 1 < ProcessInfo.processInfo.arguments.count,
           let seconds = Double(ProcessInfo.processInfo.arguments[i + 1]) {
            times.append(Date().addingTimeInterval(seconds))
        }
        #endif
        NotificationScheduler.replaceReminders(with: times)
    }
}
