import SwiftUI
import HidrataCore

/// Aba de habitos: marcar o que foi feito hoje (check sim/nao, com sequencia propria)
/// e a loja de habitos (liberada por dias seguidos batendo a meta de agua).
struct HabitsView: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.palette) private var palette
    @State private var feedback: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                header
                if let feedback {
                    Text(feedback)
                        .font(.hd(.callout))
                        .foregroundStyle(palette.text)
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(palette.card, in: RoundedRectangle(cornerRadius: 14))
                        .overlay(RoundedRectangle(cornerRadius: 14).stroke(palette.coral, lineWidth: 1))
                        .accessibilityIdentifier("habitFeedback")
                }
                myHabits
                store
            }
            .padding(.horizontal, 24)
            .padding(.top, 16)
            .padding(.bottom, 24)
        }
        .background(palette.background.ignoresSafeArea())
    }

    // MARK: cabecalho

    private var header: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Hábitos").font(.hd(.title, weight: .heavy)).foregroundStyle(palette.text)
                    .accessibilityAddTraits(.isHeader)
                Text("Marque o que você fez hoje.")
                    .font(.hd(.footnote)).foregroundStyle(palette.secondaryText)
            }
            Spacer(minLength: 0)
            VStack(spacing: 2) {
                Image(systemName: "star.circle.fill").foregroundStyle(palette.gold).font(.title2)
                Text("\(model.balance)").font(.hd(.headline, weight: .heavy)).foregroundStyle(palette.text)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Saldo: \(model.balance) pontos")
        }
    }

    // MARK: meus habitos

    private var myHabits: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Meus hábitos").font(.hd(.headline, weight: .heavy)).foregroundStyle(palette.text)
                .accessibilityAddTraits(.isHeader)
            if model.ownedHabits.isEmpty {
                Text("Você ainda não tem hábitos. Bata a meta de água por 15 dias seguidos para liberar o primeiro na loja abaixo.")
                    .font(.hd(.callout))
                    .foregroundStyle(palette.secondaryText)
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(palette.card, in: RoundedRectangle(cornerRadius: 20))
                    .overlay(RoundedRectangle(cornerRadius: 20).stroke(palette.border, lineWidth: 1))
                    .accessibilityIdentifier("noHabits")
            } else {
                ForEach(model.ownedHabits) { habitCard($0) }
            }
        }
    }

    private func habitCard(_ item: HabitItem) -> some View {
        let checked = model.isChecked(item.id)
        let streak = model.habitStreak(item.id)
        let recent = model.habitRecent(item.id)
        return HStack(spacing: 14) {
            icon(item.symbol)
            VStack(alignment: .leading, spacing: 6) {
                Text(item.name).font(.hd(.body, weight: .heavy)).foregroundStyle(palette.text)
                Text(streak == 0 ? "Comece hoje" : "\(streak) \(streak == 1 ? "dia seguido" : "dias seguidos")")
                    .font(.hd(.footnote)).foregroundStyle(palette.secondaryText)
                weekDots(recent)
            }
            Spacer(minLength: 8)
            checkButton(item, checked: checked)
        }
        .padding(14)
        .background(palette.card, in: RoundedRectangle(cornerRadius: 20))
        .overlay(RoundedRectangle(cornerRadius: 20)
            .stroke(checked ? palette.turquoise : palette.border, lineWidth: checked ? 2 : 1))
    }

    /// Quadrado grande com visto: de proposito diferente do anel e do botao "+ garrafa" da agua.
    private func checkButton(_ item: HabitItem, checked: Bool) -> some View {
        Button { model.toggleHabit(item.id) } label: {
            ZStack {
                RoundedRectangle(cornerRadius: 16)
                    .fill(checked ? palette.turquoise : Color.clear)
                RoundedRectangle(cornerRadius: 16)
                    .stroke(checked ? palette.turquoise : palette.secondaryText, lineWidth: 2.5)
                if checked {
                    Image(systemName: "checkmark")
                        .font(.system(size: 26, weight: .heavy))
                        .foregroundStyle(Color(hex: 0x0F2740))
                }
            }
            .frame(width: 56, height: 56)
            // O centro do quadrado e transparente: sem isso o toque no meio nao acionava o botao.
            .contentShape(RoundedRectangle(cornerRadius: 16))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(checked ? "Desmarcar \(item.name) de hoje" : "Marcar \(item.name) como feito hoje")
        .accessibilityAddTraits(checked ? .isSelected : [])
        .accessibilityIdentifier("habit-check-\(item.id)")
    }

    private func weekDots(_ days: [(date: Date, done: Bool)]) -> some View {
        HStack(spacing: 6) {
            ForEach(Array(days.enumerated()), id: \.offset) { index, day in
                let isToday = index == days.count - 1
                Circle()
                    .fill(day.done ? palette.turquoise : palette.track)
                    .frame(width: 12, height: 12)
                    .overlay(Circle().stroke(isToday ? palette.button : Color.clear, lineWidth: 2).padding(-3))
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Últimos 7 dias: \(days.filter(\.done).count) feitos")
    }

    // MARK: loja de habitos

    private var store: some View {
        let forStore = model.habitCatalog.filter { model.habitState(of: $0) != .owned }
        return VStack(alignment: .leading, spacing: 10) {
            Text("Loja de hábitos").font(.hd(.headline, weight: .heavy)).foregroundStyle(palette.text)
                .accessibilityAddTraits(.isHeader)
            Text("Seus dias seguidos de água: \(model.streak). Bata a meta por 15 dias para liberar os primeiros hábitos e por 30 para os outros.")
                .font(.hd(.footnote)).foregroundStyle(palette.secondaryText)
            ForEach(forStore) { storeRow($0) }
        }
    }

    private func storeRow(_ item: HabitItem) -> some View {
        let state = model.habitState(of: item)
        return HStack(spacing: 14) {
            icon(item.symbol)
            VStack(alignment: .leading, spacing: 4) {
                Text(item.name).font(.hd(.callout, weight: .heavy)).foregroundStyle(palette.text)
                switch state {
                case .locked(let daysLeft):
                    Text("Libera com \(item.requiredStreak) dias de meta · faltam \(daysLeft)")
                        .font(.hd(.footnote)).foregroundStyle(palette.secondaryText)
                    progressBar(done: item.requiredStreak - daysLeft, of: item.requiredStreak)
                case .forSale:
                    Text("\(item.price) pontos")
                        .font(.hd(.footnote)).foregroundStyle(palette.secondaryText)
                case .owned:
                    EmptyView()
                }
            }
            .layoutPriority(1)
            Spacer(minLength: 4)
            trailing(item, state)
        }
        .padding(12)
        .background(palette.card, in: RoundedRectangle(cornerRadius: 20))
        .overlay(RoundedRectangle(cornerRadius: 20).stroke(palette.border, lineWidth: 1))
    }

    @ViewBuilder private func trailing(_ item: HabitItem, _ state: HabitState) -> some View {
        switch state {
        case .locked:
            Image(systemName: "lock.fill")
                .font(.title3).foregroundStyle(palette.secondaryText)
                .frame(minWidth: 44, minHeight: 44)
                .accessibilityLabel("\(item.name) bloqueado")
        case .forSale:
            let affordable = model.balance >= item.price
            Button("Comprar") { feedback = model.buyHabit(item.id).map(Self.message) }
                .font(.hd(.subheadline, weight: .heavy))
                .foregroundStyle(affordable ? palette.buttonText : palette.secondaryText)
                .frame(minWidth: 44, minHeight: 44).padding(.horizontal, 10)
                .background(affordable ? palette.button : palette.track, in: RoundedRectangle(cornerRadius: 12))
                .accessibilityLabel("Comprar hábito \(item.name) por \(item.price) pontos")
                .accessibilityHint(affordable ? "" : "Pontos insuficientes")
                .accessibilityIdentifier("habit-buy-\(item.id)")
        case .owned:
            EmptyView()
        }
    }

    // MARK: pecas

    private func icon(_ symbol: String) -> some View {
        Image(systemName: symbol)
            .font(.system(size: 20, weight: .bold))
            .foregroundStyle(palette.button)
            .frame(width: 44, height: 44)
            .background(palette.track, in: Circle())
            .accessibilityHidden(true)
    }

    private func progressBar(done: Int, of total: Int) -> some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(palette.track)
                Capsule().fill(palette.water)
                    .frame(width: geo.size.width * CGFloat(max(0, min(done, total))) / CGFloat(max(total, 1)))
            }
        }
        .frame(height: 8)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(done) de \(total) dias")
    }

    static func message(_ error: HabitError) -> String {
        switch error {
        case .insufficientPoints: return "Pontos insuficientes. Beba mais e bata a meta!"
        case .locked(let required, let current):
            return "Bata a meta de água por \(required) dias seguidos para liberar. Você está em \(current)."
        case .alreadyOwned: return "Você já tem este hábito."
        case .notOwned: return "Compre o hábito antes de marcar."
        case .unknownHabit: return "Hábito não encontrado."
        }
    }
}
