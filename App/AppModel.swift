import Foundation
import HidrataCore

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

    // Horarios dos lembretes: fixos por enquanto (ver DECISOES.md).
    let wake = TimeOfDay(hour: 8, minute: 0)
    let sleep = TimeOfDay(hour: 22, minute: 0)

    private let storage: KeyValueStorage
    private let calculator: GoalCalculator
    private var progress: DailyProgress?
    private(set) var engine: RewardsEngine?
    private(set) var shop: Shop?
    private let profileKey = "hidrata.profile"

    init(storage: KeyValueStorage = UserDefaultsStorage(),
         calculator: GoalCalculator = WeightBasedGoalCalculator()) {
        self.storage = storage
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
        refresh()
    }

    /// Chame ao abrir o app / voltar ao primeiro plano (pega a virada do dia).
    func refresh() {
        engine?.settle()   // reconcilia pontos com as garrafas (virada de dia, meta alterada)
        bottles = progress?.bottles ?? 0
        publishGameState()
        rescheduleReminders()
    }

    /// Retorna nil se ok, ou o erro de validacao.
    func saveProfile(name: String, height: String, bottle: String) -> ProfileError? {
        do {
            let p = try ProfileValidator.validate(name: name, heightText: height, bottleText: bottle)
            storage.save(p, key: profileKey)
            apply(p)
            return nil
        } catch {
            return error as? ProfileError
        }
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

    func state(of item: ShopItem) -> ItemState { shop?.state(of: item) ?? .forSale }

    private func publishGameState() {
        balance = engine?.balance ?? 0
        streak = engine?.streak ?? 0
        skinId = shop?.equippedId(for: .skin) ?? ShopCatalog.defaultSkinId
        themeId = shop?.equippedId(for: .theme) ?? ShopCatalog.defaultThemeId
    }

    func resetProfile() { profile = nil }

    var consumedMl: Int { progress?.consumedMl ?? 0 }
    var percent: Double { progress?.percent ?? 0 }
    var goalReached: Bool { progress?.goalReached ?? false }
    var bottlesRemaining: Int { progress?.bottlesRemaining ?? 0 }

    private func rescheduleReminders() {
        let times = (try? ReminderScheduler.times(wake: wake, sleep: sleep,
                                                  bottlesRemaining: bottlesRemaining,
                                                  now: Date())) ?? []
        NotificationScheduler.replaceReminders(with: times)
    }
}
