import Foundation

public enum ShopCategory: String, Codable, CaseIterable {
    case skin   // aparencia da Gotinha
    case theme  // tema de cor do app
}

public struct ShopItem: Equatable, Identifiable {
    public let id: String
    public let name: String
    public let category: ShopCategory
    public let price: Int
}

public enum ItemState: Equatable {
    case forSale
    case owned
    case equipped
}

public enum ShopError: Error, Equatable {
    case unknownItem
    case insufficientPoints
    case alreadyOwned
    case notOwned
}

public enum ShopCatalog {
    public static let defaultSkinId = "skin_default"
    public static let defaultThemeId = "theme_default"

    /// Os dois "padrao" custam 0 e ja vem comprados (permitem voltar ao visual original).
    public static let items: [ShopItem] = [
        ShopItem(id: defaultSkinId, name: "Gotinha clássica", category: .skin, price: 0),
        ShopItem(id: "skin_glasses", name: "Gotinha com óculos", category: .skin, price: 150),
        ShopItem(id: "skin_cap", name: "Gotinha com boné", category: .skin, price: 300),
        ShopItem(id: "skin_crown", name: "Gotinha com coroa", category: .skin, price: 1500),
        ShopItem(id: defaultThemeId, name: "Azul água", category: .theme, price: 0),
        ShopItem(id: "theme_ocean", name: "Oceano profundo", category: .theme, price: 400),
        ShopItem(id: "theme_sunset", name: "Pôr do sol", category: .theme, price: 600),
        ShopItem(id: "theme_mint", name: "Menta", category: .theme, price: 800),
    ]

    public static func item(id: String) -> ShopItem? { items.first { $0.id == id } }
    public static func defaultId(for category: ShopCategory) -> String {
        category == .skin ? defaultSkinId : defaultThemeId
    }
}

struct ShopState: Codable, Equatable {
    var owned: [String] = []
    var equipped: [String: String] = [:]   // categoria.rawValue -> id
}

/// Loja: compra com os pontos do `RewardsEngine` e equipa um item por categoria.
public final class Shop {
    private let engine: RewardsEngine
    private let storage: KeyValueStorage
    private let key = "hidrata.shop"
    public let catalog: [ShopItem]

    public init(engine: RewardsEngine, storage: KeyValueStorage, catalog: [ShopItem] = ShopCatalog.items) {
        self.engine = engine
        self.storage = storage
        self.catalog = catalog
    }

    private func load() -> ShopState { storage.load(ShopState.self, key: key) ?? ShopState() }

    private func isOwned(_ item: ShopItem, _ state: ShopState) -> Bool {
        item.price == 0 || state.owned.contains(item.id)
    }

    /// Item equipado da categoria; se o salvo sumiu do catalogo ou nao e seu, cai no padrao.
    public func equippedId(for category: ShopCategory) -> String {
        let state = load()
        if let id = state.equipped[category.rawValue],
           let item = catalog.first(where: { $0.id == id }),
           item.category == category, isOwned(item, state) {
            return id
        }
        return ShopCatalog.defaultId(for: category)
    }

    public func state(of item: ShopItem) -> ItemState {
        if equippedId(for: item.category) == item.id { return .equipped }
        return isOwned(item, load()) ? .owned : .forSale
    }

    /// Quantos itens pagos voce ja comprou.
    public var paidOwnedCount: Int {
        let state = load()
        return catalog.filter { $0.price > 0 && state.owned.contains($0.id) }.count
    }

    public func canAfford(_ item: ShopItem) -> Bool { engine.balance >= item.price }

    public func buy(_ id: String) throws {
        guard let item = catalog.first(where: { $0.id == id }) else { throw ShopError.unknownItem }
        var state = load()
        guard !isOwned(item, state) else { throw ShopError.alreadyOwned }
        guard engine.spend(item.price) else { throw ShopError.insufficientPoints }
        state.owned.append(item.id)
        storage.save(state, key: key)
    }

    public func equip(_ id: String) throws {
        guard let item = catalog.first(where: { $0.id == id }) else { throw ShopError.unknownItem }
        var state = load()
        guard isOwned(item, state) else { throw ShopError.notOwned }
        state.equipped[item.category.rawValue] = item.id
        storage.save(state, key: key)
    }
}
