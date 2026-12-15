// Verificador sem dependencia de XCTest/Swift Testing (que nao existem so com Command Line Tools).
// Espelha os casos de Tests/HidrataCoreTests. Rode: swift run HidrataChecks
import Foundation
import HidrataCore

var failures = 0
var total = 0
func check(_ cond: Bool, _ label: String, line: Int = #line) {
    total += 1
    if !cond { failures += 1; print("FALHA (linha \(line)): \(label)") }
}
func cal() -> Calendar { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "UTC")!; return c }
func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 0, _ mi: Int = 0) -> Date {
    cal().date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: mi))!
}
func profile(_ n: String = "Ana", _ h: String = "1,70", _ b: String = "300") -> Result<Profile, ProfileError> {
    do { return .success(try ProfileValidator.validate(name: n, heightText: h, bottleText: b)) }
    catch { return .failure(error as! ProfileError) }
}
func err(_ n: String = "Ana", _ h: String = "1,70", _ b: String = "300") -> ProfileError? {
    if case .failure(let e) = profile(n, h, b) { return e }; return nil
}

// Calculadora
let calc = WeightBasedGoalCalculator()
check(calc.dailyGoalMl(heightMeters: 1.89, weightKg: nil) == 2750, "1,89 m sem peso = 2750")
check(calc.dailyGoalMl(heightMeters: 1.89, weightKg: 80) == 2800, "80 kg = 2800")
for h in stride(from: 1.0, through: 2.5, by: 0.07) { check(calc.dailyGoalMl(heightMeters: h, weightKg: nil) % 50 == 0, "multiplo de 50 em \(h)") }
let est = calc.dailyGoalMl(heightMeters: 1.89, weightKg: nil)
for w in [0.0, -5, Double.nan] { check(calc.dailyGoalMl(heightMeters: 1.89, weightKg: w) == est, "peso invalido \(w) cai na estimativa") }

// Validacao
if case .success(let p) = profile("Ana", "1,89", "500") { check(p.heightMeters == 1.89, "virgula") } else { check(false, "virgula") }
if case .success(let p) = profile("Ana", "1.89", "500") { check(p.heightMeters == 1.89, "ponto") } else { check(false, "ponto") }
if case .success(let p) = profile("Ana", " 1,89 ", " 500 ") { check(p.bottleMl == 500, "espacos") } else { check(false, "espacos") }
for n in ["João", "Conceição", "Inês Magalhães", "Raí", "Zoë", "  Ação  "] {
    if case .success(let p) = profile(n) { check(p.name == n.trimmingCharacters(in: .whitespaces), "acento preservado: \(n)") }
    else { check(false, "nome com acento rejeitado: \(n)") }
}
for n in ["", "   ", "\n\t"] { check(err(n) == .emptyName, "nome vazio") }
for h in ["", "abc", "1,8,9", "1..8", "nan", "inf", "-1,8", "1,8m", "١,٨٩", ","] { check(err("Ana", h) == .invalidHeightFormat, "formato altura '\(h)'") }
check(err("A", "1,00") == nil && err("A", "2,50") == nil, "limites altura")
for h in ["0,99", "2,51", "0", "189"] { check(err("A", h) == .heightOutOfRange, "altura fora '\(h)'") }
check(err("A", "1,7", "100") == nil && err("A", "1,7", "2000") == nil, "limites garrafa")
for b in ["99", "2001", "0", "-300"] { check(err("A", "1,7", b) == .bottleOutOfRange, "garrafa fora '\(b)'") }
for b in ["", "abc", "1,5", "300ml"] { check(err("A", "1,7", b) == .invalidBottleFormat, "formato garrafa '\(b)'") }

// Progresso
do {
    var now = date(2026, 12, 15, 22)
    let st = InMemoryStorage()
    let p = DailyProgress(bottleMl: 500, goalMl: 2000, storage: st, calendar: cal(), now: { now })
    check(p.bottles == 0 && !p.goalReached && p.bottlesRemaining == 4, "inicio")
    p.addBottle(); p.addBottle()
    check(p.consumedMl == 1000 && p.percent == 0.5 && p.bottlesRemaining == 2, "metade")
    p.addBottle(); p.addBottle(); p.addBottle()
    check(p.goalReached && p.percent == 1.0 && p.bottlesRemaining == 0, "meta batida e % limitado")
    now = date(2026, 12, 15, 23, 59); check(p.bottles == 5, "mesmo dia")
    let p2 = DailyProgress(bottleMl: 500, goalMl: 2000, storage: st, calendar: cal(), now: { now })
    check(p2.bottles == 5, "persistencia entre instancias")
    now = date(2026, 12, 16, 0, 1); check(p.bottles == 0, "zera na virada do dia")
    p.removeBottle(); check(p.bottles == 0, "remover nao fica negativo")
    p.addBottle(); check(p.bottles == 1, "conta no novo dia")
    let z = DailyProgress(bottleMl: 0, goalMl: 0, storage: InMemoryStorage(), calendar: cal(), now: { now })
    check(z.bottleMl == 1 && z.goalMl == 1, "protecao divisao por zero")
    let q = DailyProgress(bottleMl: 300, goalMl: 1000, storage: InMemoryStorage(), calendar: cal(), now: { now })
    check(q.bottlesRemaining == 4, "faltam arredonda pra cima")
}

// Lembretes
do {
    let wake = TimeOfDay(hour: 8, minute: 0), sleep = TimeOfDay(hour: 22, minute: 0)
    let t = try! ReminderScheduler.times(wake: wake, sleep: sleep, bottlesRemaining: 6, now: date(2026, 12, 15, 6), calendar: cal())
    check(t.count == 6 && t.allSatisfy { $0 > date(2026, 12, 15, 8) && $0 < date(2026, 12, 15, 22) }, "6 lembretes dentro da janela")
    let gaps = zip(t, t.dropFirst()).map { $1.timeIntervalSince($0) }
    check(gaps.allSatisfy { abs($0 - gaps[0]) < 0.001 }, "espacamento igual")
    let now = date(2026, 12, 15, 15)
    let t2 = try! ReminderScheduler.times(wake: wake, sleep: sleep, bottlesRemaining: 3, now: now, calendar: cal())
    check(t2.count == 3 && t2.allSatisfy { $0 > now }, "comeca de agora")
    check((try! ReminderScheduler.times(wake: wake, sleep: sleep, bottlesRemaining: 0, now: now, calendar: cal())).isEmpty, "nada faltando")
    check((try! ReminderScheduler.times(wake: wake, sleep: sleep, bottlesRemaining: 3, now: date(2026, 12, 15, 23), calendar: cal())).isEmpty, "depois de dormir")
    check((try! ReminderScheduler.times(wake: wake, sleep: sleep, bottlesRemaining: -2, now: now, calendar: cal())).isEmpty, "negativo")
    func e(_ w: TimeOfDay, _ s: TimeOfDay) -> ReminderError? {
        do { _ = try ReminderScheduler.times(wake: w, sleep: s, bottlesRemaining: 3, now: now, calendar: cal()); return nil } catch { return error as? ReminderError }
    }
    check(e(sleep, wake) == nil, "dormir \"antes\" de acordar = depois da meia-noite, vale")
    check(e(wake, wake) == .sleepNotAfterWake, "janela zero")
    check(e(TimeOfDay(hour: 25, minute: 0), sleep) == .invalidTime, "hora invalida")
}

// Recompensas e loja
func game(goal: Int = 1000, bottle: Int = 500, st: InMemoryStorage = InMemoryStorage(), clock: @escaping () -> Date)
    -> (RewardsEngine, Shop, InMemoryStorage) {
    let pr = DailyProgress(bottleMl: bottle, goalMl: goal, storage: st, calendar: cal(), now: clock)
    let eng = RewardsEngine(progress: pr, storage: st, calendar: cal(), now: clock)
    return (eng, Shop(engine: eng, storage: st), st)
}
do {
    var now = date(2026, 12, 15, 10)
    let (g, _, _) = game(clock: { now })
    check(g.balance == 0 && g.streak == 0, "comeca zerado")
    let e1 = g.addBottle()
    check(g.balance == 10 && e1.pointsDelta == 10 && !e1.goalJustReached, "garrafa = 10 pontos")
    let e2 = g.addBottle()
    check(g.balance == 10 + 10 + 30 && e2.goalJustReached && g.streak == 1, "meta = +30 e streak 1")
    g.addBottle()
    check(g.balance == 10 + 10 + 30 + 10, "garrafa extra paga so garrafa (sem bonus 2x)")
    g.settle(); g.settle()
    check(g.balance == 60, "settle idempotente")
    g.removeBottle()
    check(g.balance == 50 && g.streak == 1, "desfazer extra devolve 10 e mantem meta")
    g.removeBottle()
    check(g.balance == 10 && g.streak == 0, "desfazer abaixo da meta perde bonus de meta e streak")
    g.addBottle()
    check(g.balance == 50 && g.streak == 1, "bater de novo apos desfazer: bonus uma vez so no liquido")
    g.removeBottle(); g.removeBottle(); g.removeBottle()
    check(g.balance == 0, "tudo desfeito = 0")
    g.removeBottle()
    check(g.balance == 0, "saldo nunca negativo ao desfazer sem garrafas")
}
do { // streak: dias seguidos, marcos, pular dia, virada de mes/ano
    var now = date(2026, 12, 29, 9)
    let (g, _, st) = game(clock: { now })
    var bonuses: [Int?] = []
    for _ in 0..<5 { // 29/12 .. 02/01 (virada de ano)
        bonuses.append(g.addBottle().milestoneReached); bonuses.append(g.addBottle().milestoneReached)
        now = now.addingTimeInterval(86400)
    }
    check(g.streak == 5, "streak atravessa virada de ano (5)")
    check(bonuses.compactMap { $0 } == [3], "marco 3 pago uma vez")
    check(g.balance == 5 * (20 + 30) + 50, "saldo apos 5 dias + marco 3")
    // dia seguinte sem beber: streak ainda vale ate o fim do dia, depois quebra
    check(g.streak == 5, "hoje sem meta ainda conta ate ontem")
    now = now.addingTimeInterval(86400) // pulou um dia inteiro
    check(g.streak == 0, "pular um dia quebra a sequencia")
    g.addBottle(); g.addBottle()
    check(g.streak == 1, "recomeca em 1")
    let (g2, _, _) = game(st: st, clock: { now })
    check(g2.streak == 1 && g2.balance == g.balance, "persistencia entre instancias")
}
do { // marco de 15 dias e desfazer revoga o marco
    var now = date(2027, 2, 20, 9) // atravessa fim de fevereiro (nao bissexto)
    let (g, _, _) = game(clock: { now })
    var hit15 = false
    for d in 1...15 {
        g.addBottle()
        let ev = g.addBottle()
        if ev.milestoneReached == 15 { hit15 = true }
        if d < 15 { now = now.addingTimeInterval(86400) }
    }
    check(hit15 && g.streak == 15, "marco de 15 dias existe")
    let before = g.balance
    g.removeBottle()
    check(g.streak == 14 && g.balance == before - 10 - 30 - 400, "desfazer no dia 15 perde garrafa+meta+marco")
    check(g.nextMilestone?.days == 15 && g.nextMilestone?.remaining == 1, "proximo marco")
    g.addBottle()
    check(g.balance == before && g.streak == 15, "refazer devolve o marco uma vez")
}
do { // fuso: meia-noite local, nao UTC
    var sp = Calendar(identifier: .gregorian); sp.timeZone = TimeZone(identifier: "America/Sao_Paulo")!
    var now = sp.date(from: DateComponents(year: 2026, month: 12, day: 15, hour: 23, minute: 30))!
    let st = InMemoryStorage()
    let pr = DailyProgress(bottleMl: 500, goalMl: 500, storage: st, calendar: sp, now: { now })
    let eng = RewardsEngine(progress: pr, storage: st, calendar: sp, now: { now })
    eng.addBottle()
    now = sp.date(from: DateComponents(year: 2026, month: 12, day: 16, hour: 0, minute: 30))!
    check(eng.streak == 1, "23:30 -> 00:30 local: ontem ainda conta")
    eng.addBottle()
    check(eng.streak == 2, "novo dia local conta como dia seguinte")
}
do { // loja
    var now = date(2026, 12, 15, 10)
    let (g, shop, st) = game(clock: { now })
    let glasses = ShopCatalog.item(id: "skin_glasses")!
    check(shop.catalog.count == 8 && ShopCatalog.items.filter { $0.price > 0 }.count == 6, "6 itens a venda + 2 padrao")
    check(shop.state(of: ShopCatalog.item(id: ShopCatalog.defaultSkinId)!) == .equipped, "padrao equipado")
    do { try shop.buy("skin_glasses"); check(false, "devia falhar sem saldo") } catch { check(error as? ShopError == .insufficientPoints, "saldo insuficiente") }
    check(shop.state(of: glasses) == .forSale && g.balance == 0, "falha nao cobra nem entrega")
    do { try shop.buy("nao_existe"); check(false, "id") } catch { check(error as? ShopError == .unknownItem, "item desconhecido") }
    do { try shop.equip("skin_glasses"); check(false, "equip") } catch { check(error as? ShopError == .notOwned, "equipar sem ter comprado") }
    // juntar 150+ pontos: 4 dias (20+30 por dia = 50, + marco 3 = 50) = 250
    for _ in 0..<4 { g.addBottle(); g.addBottle(); now = now.addingTimeInterval(86400) }
    check(g.balance == 250 && shop.canAfford(glasses), "saldo 250 apos 4 dias")
    do { try shop.buy("skin_glasses") } catch { check(false, "compra deveria passar") }
    check(g.balance == 100 && shop.state(of: glasses) == .owned, "comprou: -150 e item seu")
    do { try shop.buy("skin_glasses"); check(false, "recompra") } catch { check(error as? ShopError == .alreadyOwned, "compra repetida") }
    check(g.balance == 100, "compra repetida nao cobra")
    do { try shop.equip("skin_glasses") } catch { check(false, "equip") }
    check(shop.state(of: glasses) == .equipped && shop.equippedId(for: .skin) == "skin_glasses", "equipado")
    check(shop.equippedId(for: .theme) == ShopCatalog.defaultThemeId, "um item por categoria: tema segue padrao")
    do { try shop.equip(ShopCatalog.defaultSkinId) } catch { check(false, "voltar ao padrao") }
    check(shop.state(of: glasses) == .owned, "desequipa ao trocar")
    // persistencia
    let shop2 = Shop(engine: g, storage: st)
    check(shop2.state(of: glasses) == .owned, "compras persistem")
    // desfazer depois de gastar: saldo clampa em 0, item fica
    g.removeBottle()
    check(g.balance >= 0, "saldo nao negativo apos gastar e desfazer")
}
do { // dado salvo corrompido / item removido do catalogo
    let st = InMemoryStorage()
    struct FakeShop: Codable { var owned: [String]; var equipped: [String: String] }
    st.save(FakeShop(owned: ["skin_fantasma"], equipped: ["skin": "skin_fantasma", "theme": "skin_glasses"]), key: "hidrata.shop")
    let now = date(2026, 12, 15)
    let (_, shop, _) = game(st: st, clock: { now })
    check(shop.equippedId(for: .skin) == ShopCatalog.defaultSkinId, "equipado inexistente cai no padrao")
    check(shop.equippedId(for: .theme) == ShopCatalog.defaultThemeId, "item de outra categoria nao serve de tema")
}

// Horarios no perfil
do {
    func p(_ w: TimeOfDay, _ s: TimeOfDay) -> Result<Profile, ProfileError> {
        do { return .success(try ProfileValidator.validate(name: "Ana", heightText: "1,70", bottleText: "500", wake: w, sleep: s)) }
        catch { return .failure(error as! ProfileError) }
    }
    func t(_ h: Int, _ m: Int = 0) -> TimeOfDay { TimeOfDay(hour: h, minute: m) }
    if case .success(let pr) = p(t(6, 30), t(23, 15)) { check(pr.wake == t(6, 30) && pr.sleep == t(23, 15), "horarios guardados") }
    else { check(false, "horarios validos") }
    if case .success = p(t(8), t(1)) { check(true, "x") } else { check(false, "dormir depois da meia-noite vale") }
    if case .success = p(t(8), t(12)) { check(true, "x") } else { check(false, "exatamente 4 h acordado vale") }
    for (w, s) in [(t(8), t(8)), (t(8), t(10)), (t(22), t(1)), (t(25), t(22)), (t(8), t(22, 60))] {
        if case .failure(let e) = p(w, s) { check(e == .invalidSchedule, "horario invalido \(w) \(s)") } else { check(false, "deveria rejeitar \(w) \(s)") }
    }
    check(ProfileValidator.awakeMinutes(wake: t(8), sleep: t(1)) == 17 * 60, "17 h acordado")
    check(ProfileValidator.awakeMinutes(wake: t(8), sleep: t(22)) == 14 * 60, "14 h acordado")
    // perfil salvo antes dos horarios existirem
    let old = Data(#"{"name":"Ana","heightMeters":1.7,"bottleMl":500}"#.utf8)
    let dec = try! JSONDecoder().decode(Profile.self, from: old)
    check(dec.wake == Profile.defaultWake && dec.sleep == Profile.defaultSleep, "perfil antigo usa horarios padrao")
    let withTimes = Profile(name: "Ana", heightMeters: 1.7, bottleMl: 500, wake: t(7), sleep: t(0, 30))
    let round = try! JSONDecoder().decode(Profile.self, from: JSONEncoder().encode(withTimes))
    check(round == withTimes, "perfil com horarios ida e volta")
}

// Lembretes: madrugada e varios dias
do {
    let wake = TimeOfDay(hour: 8, minute: 0), late = TimeOfDay(hour: 1, minute: 0)
    let n1 = date(2026, 12, 15, 23)
    let a = try! ReminderScheduler.times(wake: wake, sleep: late, bottlesRemaining: 4, now: n1, calendar: cal())
    check(a.count == 4 && a.allSatisfy { $0 > n1 && $0 < date(2026, 12, 16, 1) }, "dorme 01h: lembretes as 23h vao ate 01h")
    let n2 = date(2026, 12, 16, 0, 30)
    let b = try! ReminderScheduler.times(wake: wake, sleep: late, bottlesRemaining: 2, now: n2, calendar: cal())
    check(b.count == 2 && b.allSatisfy { $0 > n2 && $0 < date(2026, 12, 16, 1) }, "00h30: ainda dentro da janela de ontem")
    let n3 = date(2026, 12, 16, 3)
    let c = try! ReminderScheduler.times(wake: wake, sleep: late, bottlesRemaining: 2, now: n3, calendar: cal())
    check(c.count == 2 && c.allSatisfy { $0 > date(2026, 12, 16, 8) }, "03h: dormindo, lembretes so depois de acordar")

    let sleep = TimeOfDay(hour: 22, minute: 0)
    let now = date(2026, 12, 15, 15)
    let u = try! ReminderScheduler.upcoming(wake: wake, sleep: sleep, bottlesRemainingToday: 2, bottlesPerDay: 6,
                                            now: now, days: 3, calendar: cal())
    check(u.count == 2 + 6 + 6, "hoje (2) + amanha (6) + depois (6)")
    check(u == u.sorted() && u.allSatisfy { $0 > now }, "em ordem e no futuro")
    let tomorrow = u.filter { cal().isDate($0, inSameDayAs: date(2026, 12, 16)) }
    check(tomorrow.count == 6 && tomorrow.allSatisfy { $0 > date(2026, 12, 16, 8) && $0 < date(2026, 12, 16, 22) }, "amanha dentro da janela")
    let one = try! ReminderScheduler.upcoming(wake: wake, sleep: sleep, bottlesRemainingToday: 2, bottlesPerDay: 6, now: now, days: 1, calendar: cal())
    check(one.count == 2, "days = 1 so hoje")
    let many = try! ReminderScheduler.upcoming(wake: wake, sleep: sleep, bottlesRemainingToday: 0, bottlesPerDay: 40, now: now, days: 3, calendar: cal())
    check(many.count == ReminderScheduler.maxPending, "limite de notificacoes pendentes")
    let done = try! ReminderScheduler.upcoming(wake: wake, sleep: sleep, bottlesRemainingToday: 0, bottlesPerDay: 6, now: now, days: 2, calendar: cal())
    check(done.count == 6 && done.allSatisfy { $0 > date(2026, 12, 16, 8) }, "meta batida hoje: so os dias seguintes")
}

// Habitos
do {
    var now = date(2026, 12, 1, 10)
    let (g, shop, st) = game(clock: { now })
    let h = HabitsEngine(engine: g, storage: st, calendar: cal(), now: { now })
    let study = HabitCatalog.items[0], run = HabitCatalog.items[1], gym = HabitCatalog.items[2], read = HabitCatalog.items[3]
    check(HabitCatalog.items.count == 6 && Set(HabitCatalog.items.map(\.id)).count == 6, "catalogo de habitos")
    check(HabitCatalog.items.allSatisfy { $0.price > 0 && !$0.symbol.isEmpty && [15, 30].contains($0.requiredStreak) }, "habitos: preco, simbolo e marco")
    check(h.state(of: study) == .locked(daysLeft: 15), "sem sequencia: bloqueado")
    do { try h.buy(study.id); check(false, "compra bloqueada") }
    catch { check(error as? HabitError == .locked(requiredStreak: 15, currentStreak: 0), "bloqueado pela sequencia") }
    for _ in 0..<14 { g.addBottle(); g.addBottle(); now = now.addingTimeInterval(86400) }
    check(g.streak == 14 && h.state(of: study) == .locked(daysLeft: 1), "14 dias: falta 1")
    g.addBottle(); g.addBottle()
    check(g.streak == 15 && h.state(of: study) == .forSale, "15 dias libera a compra")
    h.syncUnlocks()
    let before = g.balance
    check(before == 1350, "saldo apos 15 dias = \(before)")
    do { try h.buy(study.id) } catch { check(false, "compra deveria passar") }
    check(g.balance == before - 300 && h.state(of: study) == .owned && h.owned.map(\.id) == [study.id], "comprou habito")
    do { try h.buy(study.id); check(false, "recompra") } catch { check(error as? HabitError == .alreadyOwned, "habito repetido") }
    check(g.balance == before - 300, "recompra nao cobra")
    do { try h.buy(read.id); check(false, "30 dias") }
    catch { check(error as? HabitError == .locked(requiredStreak: 30, currentStreak: 15), "ler pede 30 dias") }
    do { try shop.buy("theme_mint") } catch { check(false, "tema") }
    do { try h.buy(run.id); check(false, "sem saldo") } catch { check(error as? HabitError == .insufficientPoints, "sem pontos") }
    check(h.state(of: run) == .forSale && g.balance == 250, "sem saldo: nada cobrado")

    // check diario (sim/nao, com sequencia propria)
    check(!h.isChecked(study.id) && h.streak(for: study.id) == 0, "comeca sem marca")
    check(try! h.toggleCheck(study.id) == true && h.isChecked(study.id) && h.streak(for: study.id) == 1, "marcou hoje")
    check(try! h.toggleCheck(study.id) == false && !h.isChecked(study.id) && h.streak(for: study.id) == 0, "desmarcou")
    _ = try! h.toggleCheck(study.id)
    now = now.addingTimeInterval(86400)
    check(!h.isChecked(study.id) && h.streak(for: study.id) == 1, "dia novo: desmarcado, sequencia conta ate ontem")
    _ = try! h.toggleCheck(study.id)
    check(h.streak(for: study.id) == 2 && h.totalChecks(for: study.id) == 2, "2 dias seguidos")
    let rec = h.recentDays(for: study.id)
    check(rec.count == 7 && rec[6].done && rec[5].done && !rec[4].done, "ultimos 7 dias")
    check(cal().isDate(rec[6].date, inSameDayAs: now), "o ultimo dia e hoje")
    check(g.balance == 250, "habito nao rende pontos")
    let h2 = HabitsEngine(engine: g, storage: st, calendar: cal(), now: { now })
    check(h2.owned.map(\.id) == [study.id] && h2.streak(for: study.id) == 2, "habitos persistem")
    do { _ = try h.toggleCheck(run.id); check(false, "sem comprar") } catch { check(error as? HabitError == .notOwned, "marcar sem ter") }
    do { _ = try h.toggleCheck("habit_fantasma"); check(false, "desconhecido") } catch { check(error as? HabitError == .unknownHabit, "habito desconhecido") }
    now = now.addingTimeInterval(3 * 86400)
    check(h.streak(for: study.id) == 0, "pulou dias: sequencia do habito zera")
    check(g.streak == 0 && h.state(of: gym) == .forSale, "desbloqueio fica mesmo sem sequencia de agua")
}

// Historico
do {
    var now = date(2026, 12, 1, 10)
    let st = InMemoryStorage()
    let hist = HistoryStore(storage: st, calendar: cal(), now: { now })
    check(hist.records.isEmpty && hist.stats == HistoryStats(), "historico comeca vazio")
    let empty = hist.lastDays(7)
    check(empty.count == 7 && empty.allSatisfy { $0.bottles == 0 && !$0.goalReached }, "7 dias vazios")
    check(cal().isDate(empty[6].day, inSameDayAs: now), "o ultimo dia e hoje")
    hist.record(bottles: 0, bottleMl: 500, goalMl: 2750)
    check(hist.records.isEmpty, "zero garrafas nao cria registro")
    hist.record(bottles: 6, bottleMl: 500, goalMl: 2750)
    check(hist.records.count == 1 && hist.stats.totalMl == 3000 && hist.stats.totalBottles == 6, "registrou o dia")
    check(hist.stats.activeDays == 1 && hist.stats.daysGoalReached == 1 && hist.records[0].goalReached, "meta batida no dia")
    hist.record(bottles: 7, bottleMl: 500, goalMl: 2750)
    check(hist.records.count == 1 && hist.stats.totalMl == 3500, "mesmo dia atualiza, nao duplica")
    hist.record(bottles: 0, bottleMl: 500, goalMl: 2750)
    check(hist.records.isEmpty, "desfez tudo: registro some")
    hist.record(bottles: 7, bottleMl: 500, goalMl: 2750)
    now = now.addingTimeInterval(86400)
    hist.record(bottles: 3, bottleMl: 500, goalMl: 2750)
    check(hist.records.count == 2 && hist.records[0].day < hist.records[1].day, "dois dias em ordem")
    check(hist.stats.totalMl == 5000 && hist.stats.daysGoalReached == 1 && hist.stats.bestDayMl == 3500, "somas")
    check(hist.stats.averageMl == 2500, "media dos dias com registro")
    let three = hist.lastDays(3)
    check(three.count == 3 && three[0].bottles == 0 && three[0].bottleMl == 500 && three[0].goalMl == 2750 && !three[0].goalReached, "dia vazio herda meta e garrafa")
    check(three[1].bottles == 7 && three[2].bottles == 3, "dias com registro")
    check(abs(three[2].percent - 1500.0 / 2750.0) < 0.0001 && three[1].percent == 1, "percentual limitado a 1")
    now = now.addingTimeInterval(3 * 86400)
    let gap = hist.lastDays(4)
    check(gap.map(\.bottles) == [0, 3, 0, 0] || gap.map(\.bottles) == [3, 0, 0, 0], "dias pulados ficam zerados: \(gap.map(\.bottles))")
    check(HistoryStore(storage: st, calendar: cal(), now: { now }).records.count == 2, "historico persiste")
    let big = HistoryStore(storage: InMemoryStorage(), calendar: cal(), now: { now })
    for i in 0..<405 { now = now.addingTimeInterval(86400); big.record(bottles: 1, bottleMl: 500, goalMl: 2750); _ = i }
    check(big.records.count == 400, "guarda no maximo 400 dias")
}

// Conquistas
do {
    let none = AchievementCatalog.evaluate(AchievementStats())
    check(none.count == 14 && Set(none.map(\.id)).count == 14, "catalogo de conquistas")
    check(none.allSatisfy { !$0.unlocked && $0.progress == 0 && !$0.def.symbol.isEmpty && !$0.def.detail.isEmpty }, "tudo bloqueado no comeco")
    var s = AchievementStats()
    s.bottles = 1; s.bestStreak = 3; s.totalMl = 1500
    let r = AchievementCatalog.evaluate(s)
    func a(_ id: String) -> Achievement { r.first { $0.id == id }! }
    check(a("first_bottle").unlocked && a("streak_3").unlocked && !a("streak_7").unlocked && !a("first_goal").unlocked, "desbloqueio por valor")
    check(abs(a("streak_7").progress - 3.0 / 7.0) < 0.0001 && a("streak_7").progressText == "3 de 7 dias", "progresso da sequencia")
    check(a("liters_10").progressText == "1,5 de 10 L", "texto de litros: \(a("liters_10").progressText)")
    check(a("first_goal").progressText == "0 de 1 dia" && a("first_bottle").progressText == "1 de 1 garrafa", "singular")
    s.totalMl = 10_000
    check(AchievementCatalog.evaluate(s).first { $0.id == "liters_10" }!.unlocked, "10 L exatos desbloqueiam")

    // a partir dos motores
    var now = date(2026, 12, 1, 10)
    let (g, shop, st) = game(clock: { now })
    let h = HabitsEngine(engine: g, storage: st, calendar: cal(), now: { now })
    check(g.goalDaysTotal == 0 && h.bestWaterStreak == 0 && h.bestHabitStreak == 0 && shop.paidOwnedCount == 0, "motores zerados")
    for _ in 0..<15 { g.addBottle(); g.addBottle(); now = now.addingTimeInterval(86400) }
    check(g.goalDaysTotal == 15 && h.bestWaterStreak == 15, "15 dias de meta")
    _ = try? h.buy("habit_study")
    _ = try? h.toggleCheck("habit_study")
    now = now.addingTimeInterval(86400)
    _ = try? h.toggleCheck("habit_study")
    check(h.bestHabitStreak == 2, "melhor sequencia de habito = \(h.bestHabitStreak)")
    now = now.addingTimeInterval(5 * 86400)
    check(h.streak(for: "habit_study") == 0 && h.bestHabitStreak == 2, "a melhor sequencia fica depois de quebrar")
    check(g.streak == 0 && h.bestWaterStreak == 15, "melhor sequencia de agua fica")
    try? shop.buy("skin_glasses")
    check(shop.paidOwnedCount == 1, "itens pagos comprados")
}

// Resumo para widgets
do {
    let today = date(2026, 12, 15, 10)
    let snap = WidgetSnapshot(day: today, goalMl: 2750, bottleMl: 500, bottles: 3, streak: 5, name: "Ana")
    check(snap.consumedMl(on: today, calendar: cal()) == 1500 && snap.bottles(on: today, calendar: cal()) == 3, "resumo de hoje")
    check(abs(snap.percent(on: today, calendar: cal()) - 1500.0 / 2750.0) < 0.0001, "percentual")
    check(!snap.goalReached(on: today, calendar: cal()) && snap.bottlesRemaining(on: today, calendar: cal()) == 3, "faltam 3 garrafas")
    let done = WidgetSnapshot(day: today, goalMl: 2750, bottleMl: 500, bottles: 6, streak: 5, name: "Ana")
    check(done.goalReached(on: today, calendar: cal()) && done.bottlesRemaining(on: today, calendar: cal()) == 0 && done.percent(on: today, calendar: cal()) == 1, "meta batida")
    let over = WidgetSnapshot(day: today, goalMl: 1000, bottleMl: 500, bottles: 9, streak: 0, name: "")
    check(over.percent(on: today, calendar: cal()) == 1, "percentual limitado a 1")
    let tomorrow = date(2026, 12, 16, 8)
    check(snap.bottles(on: tomorrow, calendar: cal()) == 0 && snap.percent(on: tomorrow, calendar: cal()) == 0, "outro dia: zerado")
    check(snap.bottlesRemaining(on: tomorrow, calendar: cal()) == 6, "outro dia: meta cheia")
    check(snap.streak(on: today, calendar: cal()) == 5 && snap.streak(on: tomorrow, calendar: cal()) == 5, "sequencia vale hoje e no dia seguinte")
    check(snap.streak(on: date(2026, 12, 17, 9), calendar: cal()) == 0, "sequencia quebra apos um dia inteiro sem abrir")
    check(WidgetSnapshot.litersText(2750) == "2,75" && WidgetSnapshot.litersText(1500) == "1,5" && WidgetSnapshot.litersText(3000) == "3" && WidgetSnapshot.litersText(0) == "0", "texto de litros")
    let st = InMemoryStorage()
    check(WidgetSnapshot.load(from: st) == nil, "sem resumo salvo")
    snap.save(to: st)
    check(WidgetSnapshot.load(from: st) == snap, "resumo ida e volta")
    let weird = WidgetSnapshot(day: today, goalMl: 0, bottleMl: 0, bottles: -2, streak: -1, name: "x")
    check(weird.goalMl == 1 && weird.bottleMl == 1 && weird.bottles == 0 && weird.streak == 0, "valores invalidos sao limitados")
    check(WidgetSnapshot.keychainGroupSuffix.hasPrefix("dev."), "id do grupo de keychain")
}

// Garrafas tocadas no widget
do {
    let today = date(2026, 12, 15, 10), tomorrow = date(2026, 12, 16, 9), c = cal()
    let snap = WidgetSnapshot(day: today, goalMl: 2750, bottleMl: 500, bottles: 3, streak: 5, name: "Ana")
    check(snap.applying(pending: [], on: today, calendar: c) == snap, "sem toques: igual")
    let two = snap.applying(pending: [today, today.addingTimeInterval(60)], on: today, calendar: c)
    check(two.bottles == 5 && two.consumedMl(on: today, calendar: c) == 2500 && two.streak == 5, "dois toques somam")
    check(snap.applying(pending: [date(2026, 12, 14, 20)], on: today, calendar: c) == snap, "toque de outro dia nao conta")
    let next = snap.applying(pending: [tomorrow], on: tomorrow, calendar: c)
    check(next.bottles(on: tomorrow, calendar: c) == 1 && next.day == c.startOfDay(for: tomorrow), "dia novo comeca dos toques")
    let st = InMemoryStorage()
    check(PendingBottles.load(from: st).taps.isEmpty, "fila comeca vazia")
    PendingBottles.append(today, to: st); PendingBottles.append(tomorrow, to: st); PendingBottles.append(tomorrow, to: st)
    check(PendingBottles.load(from: st).taps.count == 3, "fila guarda os toques")
    PendingBottles.remove(first: 2, from: st)
    check(PendingBottles.load(from: st).taps == [tomorrow], "remove os mais antigos")
    PendingBottles.append(today, to: st)
    PendingBottles.remove(first: 99, from: st)
    check(PendingBottles.load(from: st).taps.isEmpty, "remover mais que o total esvazia")
    PendingBottles.remove(first: -3, from: st)
    check(PendingBottles.load(from: st).taps.isEmpty, "quantidade negativa nao quebra")
    for _ in 0..<250 { PendingBottles.append(today, to: st) }
    check(PendingBottles.load(from: st).taps.count == PendingBottles.maxTaps, "fila tem tamanho maximo")
    // historico de dia passado
    var now = date(2026, 12, 15, 10)
    let h = HistoryStore(storage: InMemoryStorage(), calendar: c, now: { now })
    h.addPastBottle(on: date(2026, 12, 14, 22), bottleMl: 500, goalMl: 2750)
    h.addPastBottle(on: date(2026, 12, 14, 23), bottleMl: 500, goalMl: 2750)
    check(h.records.count == 1 && h.records[0].bottles == 2, "dois toques de ontem no historico")
    h.record(bottles: 3, bottleMl: 500, goalMl: 2750)
    now = date(2026, 12, 15, 11)
    h.addPastBottle(on: date(2026, 12, 14, 8), bottleMl: 500, goalMl: 2750)
    check(h.records.count == 2 && h.records[0].bottles == 3 && h.records[1].bottles == 3, "soma no dia existente sem mexer em hoje")
}

print("\(total - failures)/\(total) verificacoes OK")
exit(failures == 0 ? 0 : 1)
