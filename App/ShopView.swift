import SwiftUI
import HidrataCore

struct ShopView: View {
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
                        .accessibilityAddTraits(.updatesFrequently)
                }
                section("Gotinha", category: .skin)
                section("Temas", category: .theme)
            }
            .padding(.horizontal, 24)
            .padding(.top, 16)
            .padding(.bottom, 24)
        }
        .background(palette.background.ignoresSafeArea())
    }

    private var header: some View {
        HStack(spacing: 14) {
            GotinhaView(skinId: model.skinId, cheering: true)
                .frame(width: 56, height: 61)
            VStack(alignment: .leading, spacing: 2) {
                Text("Loja").font(.hd(.title, weight: .heavy)).foregroundStyle(palette.text)
                Text("Beba, bata a meta e troque pontos por itens.")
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

    private func section(_ title: String, category: ShopCategory) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.hd(.headline, weight: .heavy)).foregroundStyle(palette.text)
                .accessibilityAddTraits(.isHeader)
            ForEach(ShopCatalog.items.filter { $0.category == category }) { item in
                row(item)
            }
        }
    }

    private func row(_ item: ShopItem) -> some View {
        let state = model.state(of: item)
        return HStack(spacing: 14) {
            preview(item)
            VStack(alignment: .leading, spacing: 2) {
                Text(item.name).font(.hd(.callout, weight: .heavy)).foregroundStyle(palette.text)
                    .lineLimit(2).minimumScaleFactor(0.85)
                Text(subtitle(item, state))
                    .font(.hd(.footnote)).foregroundStyle(palette.secondaryText)
                    .lineLimit(2).minimumScaleFactor(0.85)
            }
            .layoutPriority(1)
            Spacer(minLength: 4)
            actionButton(item, state)
        }
        .padding(12)
        .background(palette.card, in: RoundedRectangle(cornerRadius: 20))
        .overlay(RoundedRectangle(cornerRadius: 20)
            .stroke(state == .equipped ? palette.button : palette.border, lineWidth: state == .equipped ? 2 : 1))
    }

    @ViewBuilder private func preview(_ item: ShopItem) -> some View {
        switch item.category {
        case .skin:
            GotinhaView(skinId: item.id).frame(width: 44, height: 48)
        case .theme:
            let p = Palette.palette(forTheme: item.id, scheme: .light)
            HStack(spacing: 0) {
                Rectangle().fill(p.background)
                Rectangle().fill(p.water)
                Rectangle().fill(p.button)
            }
            .frame(width: 48, height: 32)
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(palette.border, lineWidth: 1))
            .accessibilityHidden(true)
        }
    }

    private func subtitle(_ item: ShopItem, _ state: ItemState) -> String {
        switch state {
        case .equipped: return "Em uso"
        case .owned: return "Você já tem"
        case .forSale:
            let missing = item.price - model.balance
            return missing > 0 ? "\(item.price) pontos · faltam \(missing)" : "\(item.price) pontos"
        }
    }

    @ViewBuilder private func actionButton(_ item: ShopItem, _ state: ItemState) -> some View {
        switch state {
        case .equipped:
            Image(systemName: "checkmark.circle.fill")
                .font(.title2).foregroundStyle(palette.turquoise)
                .frame(minWidth: 44, minHeight: 44)
                .accessibilityLabel("\(item.name) equipado")
        case .owned:
            Button("Equipar") { feedback = model.equip(item.id).map(Self.message) }
                .font(.hd(.subheadline, weight: .heavy))
                .foregroundStyle(palette.button)
                .frame(minWidth: 44, minHeight: 44).padding(.horizontal, 8)
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(palette.button, lineWidth: 1.5))
                .accessibilityLabel("Equipar \(item.name)")
        case .forSale:
            let affordable = model.balance >= item.price
            Button("Comprar") { feedback = model.buy(item.id).map(Self.message) }
                .font(.hd(.subheadline, weight: .heavy))
                // Sem saldo: fundo neutro e texto escuro (contraste legivel), em vez de botao apagado.
                .foregroundStyle(affordable ? palette.buttonText : palette.secondaryText)
                .frame(minWidth: 44, minHeight: 44).padding(.horizontal, 10)
                .background(affordable ? palette.button : palette.track,
                            in: RoundedRectangle(cornerRadius: 12))
                .accessibilityLabel("Comprar \(item.name) por \(item.price) pontos")
                .accessibilityHint(affordable ? "" : "Pontos insuficientes")
        }
    }

    static func message(_ error: ShopError) -> String {
        switch error {
        case .insufficientPoints: return "Pontos insuficientes. Beba mais e bata a meta!"
        case .alreadyOwned: return "Você já tem este item."
        case .notOwned: return "Compre o item antes de equipar."
        case .unknownItem: return "Item não encontrado."
        }
    }
}
