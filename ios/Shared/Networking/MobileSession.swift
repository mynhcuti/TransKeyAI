import Foundation

/// One private beta credential scoped to the exact configured HTTPS base URL.
public struct MobileSession: Codable, Sendable {
    private let endpoint: String
    private let token: String

    public init?(baseURL: URL, token: String) {
        guard baseURL.scheme?.lowercased() == "https", baseURL.host != nil,
              baseURL.user == nil, baseURL.password == nil, baseURL.query == nil,
              baseURL.fragment == nil, token.utf8.count == 46,
              token.range(of: "^tk_[A-Za-z0-9_-]{43}$", options: .regularExpression) != nil else {
            return nil
        }
        self.endpoint = baseURL.absoluteString
        self.token = token
    }

    public func authorization(for baseURL: URL) -> String? {
        guard endpoint == baseURL.absoluteString, MobileSession(baseURL: baseURL, token: token) != nil else {
            return nil
        }
        return "Bearer " + token
    }
}
