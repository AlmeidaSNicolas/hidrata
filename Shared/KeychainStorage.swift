import Foundation
import Security
import HidrataCore

/// `KeyValueStorage` no Keychain, num grupo que o app e o widget compartilham.
///
/// Por que Keychain e nao App Group: o jeito normal de um widget ler dados do app e um App Group, mas a conta
/// gratuita da Apple nao pode registrar App Groups. O grupo de Keychain compartilhado funciona com o perfil
/// gratuito (que traz o curinga "TIME.*") e e igualmente privado: so apps do mesmo time leem.
/// Guarda so o resumo do widget (agua do dia, meta, sequencia e o primeiro nome) e a fila de toques do botao;
/// nada de saude alem disso. Os itens do Keychain sobrevivem a desinstalacao do app.
struct KeychainStorage: KeyValueStorage {
    static let sharedGroupSuffix = WidgetSnapshot.keychainGroupSuffix
    private let service = "hidrata.shared"

    /// "TIME.dev.almeidasnicolas.hidrata.shared": o prefixo do time e descoberto perguntando ao Keychain qual e o
    /// grupo padrao deste processo ("TIME.<bundle id>"), assim nada de ID de time fixo no codigo.
    private static let group: String? = {
        let probe: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: "hidrata.probe",
            kSecAttrAccount as String: "probe",
            kSecReturnAttributes as String: true,
        ]
        var result: AnyObject?
        var status = SecItemCopyMatching(probe as CFDictionary, &result)
        if status == errSecItemNotFound {
            var add = probe
            add[kSecValueData as String] = Data([0])
            status = SecItemAdd(add as CFDictionary, &result)
        }
        guard status == errSecSuccess, let attrs = result as? [String: Any],
              let group = attrs[kSecAttrAccessGroup as String] as? String,
              let team = group.split(separator: ".").first else { return nil }
        return "\(team).\(sharedGroupSuffix)"
    }()

    private func query(_ key: String, group: String?) -> [String: Any] {
        var q: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key,
        ]
        if let group { q[kSecAttrAccessGroup as String] = group }
        return q
    }

    func load<T: Decodable>(_ type: T.Type, key: String) -> T? {
        for group in [Self.group, nil] {
            var q = query(key, group: group)
            q[kSecReturnData as String] = true
            q[kSecMatchLimit as String] = kSecMatchLimitOne
            var result: AnyObject?
            if SecItemCopyMatching(q as CFDictionary, &result) == errSecSuccess, let data = result as? Data,
               let value = try? JSONDecoder().decode(T.self, from: data) { return value }
        }
        return nil
    }

    func save<T: Encodable>(_ value: T, key: String) {
        guard let data = try? JSONEncoder().encode(value) else { return }
        // grupo compartilhado primeiro; se o processo nao tiver o direito (ex.: build sem assinatura), cai no padrao
        for group in [Self.group, nil] {
            let q = query(key, group: group)
            let update: [String: Any] = [
                kSecValueData as String: data,
                kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlock,
            ]
            var status = SecItemUpdate(q as CFDictionary, update as CFDictionary)
            if status == errSecItemNotFound {
                var add = q
                add.merge(update) { $1 }
                status = SecItemAdd(add as CFDictionary, nil)
            }
            if status == errSecSuccess { return }
        }
    }
}
