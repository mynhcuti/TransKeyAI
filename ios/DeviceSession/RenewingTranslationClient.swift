import Foundation
import CryptoKit
import TransKeyCore

protocol SessionStore: Sendable {
    func load() -> MobileSession?
    func replace(_ old: MobileSession, with updated: MobileSession) -> Bool
}

struct RenewingTranslationClient: TranslationClientProtocol {
    let baseURL: URL
    let session: URLSession
    let store: SessionStore
    let now: @Sendable () -> Date

    init(baseURL: URL, session: URLSession? = nil, store: SessionStore = SessionKeychain(),
         now: @escaping @Sendable () -> Date = { Date() }) {
        self.baseURL = baseURL
        self.session = session ?? URLSession(configuration: TranslationAPIClient.makeExtensionSafeConfiguration())
        self.store = store
        self.now = now
    }

    private struct TokenPair: Decodable {
        let access_token: String
        let refresh_token: String
        let expires_in: Int
        let refresh_expires_in: Int
    }

    private func client(_ record: MobileSession?) -> TranslationAPIClient {
        TranslationAPIClient(baseURL: baseURL, session: session, mobileSession: record)
    }

    /// Called explicitly when pairing or lazily on a live translation.
    func exchange(_ record: MobileSession) async throws -> MobileSession {
        guard let header = record.authorization(for: baseURL) else {
            throw TranslationClientError.invalidEndpointURL
        }
        let credential = record.refreshToken ?? String(header.dropFirst(7))
        let key: Curve25519.Signing.PrivateKey
        if let data = record.deviceKey {
            key = try Curve25519.Signing.PrivateKey(rawRepresentation: data)
        } else {
            key = Curve25519.Signing.PrivateKey()
        }
        let issuedAt = now()
        let stamp = String(Int(issuedAt.timeIntervalSince1970)) + "." + UUID().uuidString
        let input = "TransKeyAI.refresh.v1\n" + stamp + "\n" + credential
        let signature = try key.signature(for: Data(input.utf8))
        let data = try await client(nil).exchange(
            credential: credential, publicKey: key.publicKey.rawRepresentation.base64EncodedString(),
            stamp: stamp, signature: signature.base64EncodedString()
        )
        guard !Task.isCancelled else { throw TranslationClientError.cancelled }
        guard let pair = try? JSONDecoder().decode(TokenPair.self, from: data),
              (301...86400).contains(pair.expires_in), pair.refresh_expires_in > pair.expires_in,
              let next = MobileSession(baseURL: baseURL, access: pair.access_token,
                                       refresh: pair.refresh_token, key: key.rawRepresentation,
                                       renewAfter: issuedAt.addingTimeInterval(Double(pair.expires_in - 300))) else {
            throw TranslationClientError.invalidResponse
        }
        return next
    }

    private func renew(_ original: MobileSession) async throws -> MobileSession {
        let next = try await exchange(original)
        if store.replace(original, with: next) { return next }
        // A concurrent refresh from the other process may have won. Never re-add a deleted item.
        if let latest = store.load(), latest != original, latest.deviceKey == next.deviceKey,
           latest.authorization(for: baseURL) != nil { return latest }
        throw TranslationClientError.networkFailure("Không lưu được phiên. Kiểm tra lại kết nối trong ứng dụng.")
    }

    func translate(_ request: TranslationRequest) async throws -> TranslationResponse {
        let text = request.text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { throw TranslationClientError.emptyInput }
        guard text.count <= AppGroupConfig.maxTranslationCharacters else {
            throw TranslationClientError.inputTooLong(maxCharacters: AppGroupConfig.maxTranslationCharacters)
        }
        guard let record = store.load(), record.authorization(for: baseURL) != nil else {
            // Preserve unauthenticated local development servers.
            return try await client(nil).translate(request)
        }
        if (record.renewAfter ?? .distantPast) <= now() {
            let next = try await renew(record)
            return try await client(next).translate(request)
        }
        do {
            return try await client(record).translate(request)
        } catch TranslationClientError.serverError(statusCode: 401, message: _) {
            // Retry exactly once, only after a successful renewal.
            let next = try await renew(record)
            return try await client(next).translate(request)
        }
    }
}
