import Foundation

public protocol KeyValueStorage {
    func load<T: Decodable>(_ type: T.Type, key: String) -> T?
    func save<T: Encodable>(_ value: T, key: String)
}

/// Implementacao real (usa UserDefaults + JSON).
public struct UserDefaultsStorage: KeyValueStorage {
    private let defaults: UserDefaults
    public init(defaults: UserDefaults = .standard) { self.defaults = defaults }

    public func load<T: Decodable>(_ type: T.Type, key: String) -> T? {
        guard let data = defaults.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }

    public func save<T: Encodable>(_ value: T, key: String) {
        if let data = try? JSONEncoder().encode(value) { defaults.set(data, forKey: key) }
    }
}

/// Fake para testes.
public final class InMemoryStorage: KeyValueStorage {
    private var store: [String: Data] = [:]
    public init() {}

    public func load<T: Decodable>(_ type: T.Type, key: String) -> T? {
        guard let data = store[key] else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }

    public func save<T: Encodable>(_ value: T, key: String) {
        store[key] = try? JSONEncoder().encode(value)
    }
}
