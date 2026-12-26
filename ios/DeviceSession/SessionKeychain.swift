import Foundation
import Security
import TransKeyCore

protocol KeychainBackend: Sendable {
    func copyMatching(accessGroup: String?) -> (status: OSStatus, data: Data?)
    func update(accessGroup: String?, data: Data, setAccessible: Bool) -> OSStatus
    func add(accessGroup: String?, data: Data) -> OSStatus
    func delete(accessGroup: String?) -> OSStatus
}

private struct SystemKeychainBackend: KeychainBackend {
    private static func baseQuery(accessGroup: String?) -> [String: Any] {
        var query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: "TransKeyAI.MobileSession",
            kSecAttrAccount as String: "private-beta"
        ]
        if let accessGroup {
            query[kSecAttrAccessGroup as String] = accessGroup
        }
        return query
    }

    func copyMatching(accessGroup: String?) -> (status: OSStatus, data: Data?) {
        var lookup = Self.baseQuery(accessGroup: accessGroup)
        lookup[kSecReturnData as String] = true
        var result: CFTypeRef?
        let status = SecItemCopyMatching(lookup as CFDictionary, &result)
        return (status, result as? Data)
    }

    func update(accessGroup: String?, data: Data, setAccessible: Bool) -> OSStatus {
        var changes: [String: Any] = [kSecValueData as String: data]
        if setAccessible {
            changes[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        }
        return SecItemUpdate(Self.baseQuery(accessGroup: accessGroup) as CFDictionary, changes as CFDictionary)
    }

    func add(accessGroup: String?, data: Data) -> OSStatus {
        let item = Self.baseQuery(accessGroup: accessGroup).merging([
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        ]) { _, new in new }
        return SecItemAdd(item as CFDictionary, nil)
    }

    func delete(accessGroup: String?) -> OSStatus {
        SecItemDelete(Self.baseQuery(accessGroup: accessGroup) as CFDictionary)
    }
}

struct SessionKeychain: SessionStore {
    struct StoredSession: Equatable, Sendable {
        let session: MobileSession
        let accessGroup: String?
        let isSharedWithKeyboard: Bool
    }

    enum SaveResult: Equatable, Sendable {
        case saved(accessGroup: String?, isSharedWithKeyboard: Bool)
        case failed(status: OSStatus, attemptedGroups: [String])
    }

    private let backend: KeychainBackend
    private let candidateAccessGroups: [String]

    init(
        backend: KeychainBackend = SystemKeychainBackend(),
        candidateAccessGroups: [String] = AppGroupConfig.keychainAccessGroupCandidates
    ) {
        self.backend = backend
        self.candidateAccessGroups = candidateAccessGroups
    }

    func load() -> MobileSession? {
        loadEntry()?.session
    }

    func loadEntry() -> StoredSession? {
        for group in candidateAccessGroups {
            let result = backend.copyMatching(accessGroup: group)
            if result.status == errSecSuccess,
               let data = result.data,
               let decoded = try? JSONDecoder().decode(MobileSession.self, from: data) {
                return StoredSession(session: decoded, accessGroup: group, isSharedWithKeyboard: true)
            }
        }

        let fallback = backend.copyMatching(accessGroup: nil)
        if fallback.status == errSecSuccess,
           let data = fallback.data,
           let decoded = try? JSONDecoder().decode(MobileSession.self, from: data) {
            return StoredSession(session: decoded, accessGroup: nil, isSharedWithKeyboard: false)
        }
        return nil
    }

    func replace(_ old: MobileSession, with updated: MobileSession) -> Bool {
        guard let existing = loadEntry(),
              existing.session == old,
              let data = try? JSONEncoder().encode(updated) else {
            return false
        }
        return backend.update(accessGroup: existing.accessGroup, data: data, setAccessible: false) == errSecSuccess
    }

    func saveWithResult(_ session: MobileSession) -> SaveResult {
        guard let data = try? JSONEncoder().encode(session) else {
            return .failed(status: errSecParam, attemptedGroups: candidateAccessGroups)
        }

        var lastStatus: OSStatus = errSecMissingEntitlement
        for group in candidateAccessGroups {
            var status = backend.update(accessGroup: group, data: data, setAccessible: true)
            if status == errSecItemNotFound {
                status = backend.add(accessGroup: group, data: data)
            }
            if status == errSecSuccess {
                for other in candidateAccessGroups where other != group {
                    _ = backend.delete(accessGroup: other)
                }
                return .saved(accessGroup: group, isSharedWithKeyboard: true)
            }
            lastStatus = status
            if !Self.isEntitlementOrParamError(status) {
                return .failed(status: status, attemptedGroups: candidateAccessGroups)
            }
        }

        // No shared App Group / Keychain Access Group is entitled on this build:
        // fall back to the target's default Keychain so the Main App stays usable while surfacing a warning.
        var fallbackStatus = backend.update(accessGroup: nil, data: data, setAccessible: true)
        if fallbackStatus == errSecItemNotFound {
            fallbackStatus = backend.add(accessGroup: nil, data: data)
        }
        if fallbackStatus == errSecSuccess {
            return .saved(accessGroup: nil, isSharedWithKeyboard: false)
        }
        return .failed(
            status: fallbackStatus != errSecSuccess ? fallbackStatus : lastStatus,
            attemptedGroups: candidateAccessGroups
        )
    }

    func remove() -> Bool {
        var sawValidResult = false
        var sawUnexpectedError = false

        for group in candidateAccessGroups {
            let status = backend.delete(accessGroup: group)
            if status == errSecSuccess || status == errSecItemNotFound {
                sawValidResult = true
            } else if !Self.isEntitlementOrParamError(status) {
                sawUnexpectedError = true
            }
        }

        let fallbackStatus = backend.delete(accessGroup: nil)
        if fallbackStatus == errSecSuccess || fallbackStatus == errSecItemNotFound {
            sawValidResult = true
        } else if !Self.isEntitlementOrParamError(fallbackStatus) {
            sawUnexpectedError = true
        }

        return !sawUnexpectedError && sawValidResult
    }

    private static func isEntitlementOrParamError(_ status: OSStatus) -> Bool {
        status == errSecMissingEntitlement || status == errSecParam
    }

    static func load() -> MobileSession? {
        SessionKeychain().load()
    }

    static func loadEntry() -> StoredSession? {
        SessionKeychain().loadEntry()
    }

    static func saveWithResult(_ session: MobileSession) -> SaveResult {
        SessionKeychain().saveWithResult(session)
    }

    static func save(_ session: MobileSession) -> Bool {
        if case .saved = saveWithResult(session) {
            return true
        }
        return false
    }

    static func remove() -> Bool {
        SessionKeychain().remove()
    }
}
