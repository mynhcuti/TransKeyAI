import Foundation
import Security
import TransKeyCore

struct SessionKeychain: SessionStore {
    func load() -> MobileSession? { Self.load() }

    func replace(_ old: MobileSession, with updated: MobileSession) -> Bool {
        guard Self.load() == old, let data = try? JSONEncoder().encode(updated) else { return false }
        let changes: [String: Any] = [kSecValueData as String: data]
        return SecItemUpdate(Self.query as CFDictionary, changes as CFDictionary) == errSecSuccess
    }

    private static var query: [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: "TransKeyAI.MobileSession",
            kSecAttrAccount as String: "private-beta",
            kSecAttrAccessGroup as String: AppGroupConfig.suiteName
        ]
    }

    static func load() -> MobileSession? {
        var lookup = query
        lookup[kSecReturnData as String] = true
        var result: CFTypeRef?
        guard SecItemCopyMatching(lookup as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data else { return nil }
        return try? JSONDecoder().decode(MobileSession.self, from: data)
    }

    static func save(_ session: MobileSession) -> Bool {
        guard let data = try? JSONEncoder().encode(session) else { return false }
        let changes: [String: Any] = [
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        ]
        let status = SecItemUpdate(query as CFDictionary, changes as CFDictionary)
        if status == errSecItemNotFound {
            let item = query.merging(changes) { _, new in new }
            return SecItemAdd(item as CFDictionary, nil) == errSecSuccess
        }
        return status == errSecSuccess
    }

    static func remove() -> Bool {
        let status = SecItemDelete(query as CFDictionary)
        return status == errSecSuccess || status == errSecItemNotFound
    }
}
