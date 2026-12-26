import Foundation

/// Optional renewal fields preserve decoding of v0.3.0 Keychain records.
public struct MobileSession: Codable, Equatable, Sendable {
    private let endpoint: String
    private let token: String
    public let renewAfter: Date?
    public let refreshToken: String?
    public let deviceKey: Data?

    private static func secure(_ url: URL) -> Bool {
        url.scheme?.lowercased() == "https" && url.host != nil &&
        url.user == nil && url.password == nil && url.query == nil && url.fragment == nil
    }

    public init?(baseURL: URL, token: String) {
        guard Self.secure(baseURL), token.utf8.count == 46,
              token.range(of: "^tk_[A-Za-z0-9_-]{43}$", options: .regularExpression) != nil else {
            return nil
        }
        endpoint = baseURL.absoluteString
        self.token = token
        renewAfter = nil
        refreshToken = nil
        deviceKey = nil
    }

    public init?(baseURL: URL, access: String, refresh: String, key: Data, renewAfter: Date) {
        guard Self.secure(baseURL), key.count == 32,
              Self.valid(access, prefix: "a1."), Self.valid(refresh, prefix: "r1.") else { return nil }
        endpoint = baseURL.absoluteString
        token = access
        refreshToken = refresh
        deviceKey = key
        self.renewAfter = renewAfter
    }

    private static func valid(_ value: String, prefix: String) -> Bool {
        value.hasPrefix(prefix) && (4...512).contains(value.utf8.count) &&
        value.range(of: "[^a-zA-Z0-9_.-]", options: .regularExpression) == nil
    }

    public func authorization(for baseURL: URL) -> String? {
        guard endpoint == baseURL.absoluteString, Self.secure(baseURL) else { return nil }
        if let refresh = refreshToken {
            guard Self.valid(token, prefix: "a1."), Self.valid(refresh, prefix: "r1."),
                  renewAfter != nil, deviceKey?.count == 32 else { return nil }
        } else if MobileSession(baseURL: baseURL, token: token) == nil {
            return nil
        }
        return "Bearer " + token
    }
}
