import XCTest
import CryptoKit
import Security
#if SWIFT_PACKAGE
@testable import DeviceSession
#endif
@testable import TransKeyCore

private final class StubURLProtocol: URLProtocol {
    static var requestHandler: ((URLRequest) throws -> (HTTPURLResponse, Data))?

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let handler = Self.requestHandler else {
            client?.urlProtocol(self, didFailWithError: URLError(.badServerResponse))
            return
        }
        do {
            let (response, data) = try handler(request)
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() {}
}

private final class TestSessionStore: SessionStore, @unchecked Sendable {
    var value: MobileSession?
    var replacements = 0

    func load() -> MobileSession? { value }

    func replace(_ old: MobileSession, with updated: MobileSession) -> Bool {
        guard value == old else { return false }
        value = updated
        replacements += 1
        return true
    }
}

private final class MockKeychainBackend: KeychainBackend, @unchecked Sendable {
    private let lock = NSLock()
    var entitledGroups: Set<String>
    var allowDefaultGroup: Bool = true
    var storage: [String: Data] = [:]

    init(entitledGroups: Set<String>) {
        self.entitledGroups = entitledGroups
    }

    private func storageKey(for accessGroup: String?) -> String {
        accessGroup ?? "__default__"
    }

    private func isEntitled(_ accessGroup: String?) -> Bool {
        if let group = accessGroup {
            return entitledGroups.contains(group)
        }
        return allowDefaultGroup
    }

    func copyMatching(accessGroup: String?) -> (status: OSStatus, data: Data?) {
        lock.lock()
        defer { lock.unlock() }
        guard isEntitled(accessGroup) else { return (errSecMissingEntitlement, nil) }
        guard let data = storage[storageKey(for: accessGroup)] else { return (errSecItemNotFound, nil) }
        return (errSecSuccess, data)
    }

    func update(accessGroup: String?, data: Data, setAccessible: Bool) -> OSStatus {
        lock.lock()
        defer { lock.unlock() }
        guard isEntitled(accessGroup) else { return errSecMissingEntitlement }
        let key = storageKey(for: accessGroup)
        guard storage[key] != nil else { return errSecItemNotFound }
        storage[key] = data
        return errSecSuccess
    }

    func add(accessGroup: String?, data: Data) -> OSStatus {
        lock.lock()
        defer { lock.unlock() }
        guard isEntitled(accessGroup) else { return errSecMissingEntitlement }
        let key = storageKey(for: accessGroup)
        guard storage[key] == nil else { return errSecDuplicateItem }
        storage[key] = data
        return errSecSuccess
    }

    func delete(accessGroup: String?) -> OSStatus {
        lock.lock()
        defer { lock.unlock() }
        guard isEntitled(accessGroup) else { return errSecMissingEntitlement }
        let key = storageKey(for: accessGroup)
        guard storage.removeValue(forKey: key) != nil else { return errSecItemNotFound }
        return errSecSuccess
    }
}

final class TranslationAPIClientTests: XCTestCase {
    private func renewableClient(_ store: TestSessionStore) -> RenewingTranslationClient {
        RenewingTranslationClient(baseURL: baseURL, session: session, store: store)
    }

    private func legacy(_ store: TestSessionStore) throws {
        let code = "tk_" + String(repeating: "x", count: 43)
        let json = #"{"endpoint":"https://api.transkeyai.test","token":"\#(code)"}"#
        store.value = try JSONDecoder().decode(MobileSession.self, from: Data(json.utf8))
    }

    func testMigrationSignsProofCachesAccessAndRenewsWithoutSendingSource() async throws {
        let store = TestSessionStore()
        try legacy(store)
        var calls: [String] = []
        var renewals = 0
        var key: String?
        var refuseOnce = false
        StubURLProtocol.requestHandler = { request in
            let url = try XCTUnwrap(request.url)
            calls.append(url.path)
            let header = try XCTUnwrap(request.value(forHTTPHeaderField: "Authorization"))
            let ok = HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)!
            if url.path == "/v1/session/refresh" {
                XCTAssertNil(request.httpBody)
                XCTAssertNil(request.httpBodyStream)
                let pub = try XCTUnwrap(request.value(forHTTPHeaderField: "X-Device-Key"))
                if let previous = key { XCTAssertEqual(pub, previous) }
                key = pub
                let publicKey = try Curve25519.Signing.PublicKey(rawRepresentation: XCTUnwrap(Data(base64Encoded: pub)))
                let stamp = try XCTUnwrap(request.value(forHTTPHeaderField: "X-Device-Stamp"))
                let sig = try XCTUnwrap(request.value(forHTTPHeaderField: "X-Device-Signature"))
                let input = "TransKeyAI.refresh.v1\n" + stamp + "\n" + String(header.dropFirst(7))
                XCTAssertTrue(publicKey.isValidSignature(try XCTUnwrap(Data(base64Encoded: sig)), for: Data(input.utf8)))
                XCTAssertTrue(header.hasPrefix(renewals == 0 ? "Bearer tk_" : "Bearer r1."))
                renewals += 1
                let result = #"{"access_token":"a1.access\#(renewals)","refresh_token":"r1.refresh\#(renewals)","expires_in":86400,"refresh_expires_in":7776000}"#
                return (ok, Data(result.utf8))
            }
            XCTAssertEqual(header, "Bearer a1.access\(renewals)")
            if refuseOnce {
                refuseOnce = false
                return (HTTPURLResponse(url: url, statusCode: 401, httpVersion: nil, headerFields: nil)!, Data())
            }
            return (ok, Data(#"{"success":true,"translated_text":"你好","source_language":"vi","target_language":"zh-CN"}"#.utf8))
        }
        let input = TranslationRequest(text: "Xin chào")
        _ = try await renewableClient(store).translate(input)
        _ = try await renewableClient(store).translate(input)
        XCTAssertEqual(calls, ["/v1/session/refresh", "/v1/translate", "/v1/translate"])
        let saved = try XCTUnwrap(store.value)
        store.value = try JSONDecoder().decode(MobileSession.self, from: JSONEncoder().encode(saved))
        refuseOnce = true
        _ = try await renewableClient(store).translate(input)
        XCTAssertEqual(Array(calls.suffix(3)), ["/v1/translate", "/v1/session/refresh", "/v1/translate"])
        let future = Date().addingTimeInterval(86401)
        let later = RenewingTranslationClient(baseURL: baseURL, session: session, store: store, now: { future })
        _ = try await later.translate(input)
        XCTAssertEqual(Array(calls.suffix(2)), ["/v1/session/refresh", "/v1/translate"])
        XCTAssertEqual(store.replacements, 3)
    }

    func testFailedRenewalPreservesKeychainAndNeverSendsText() async throws {
        let store = TestSessionStore()
        try legacy(store)
        let original = store.value
        for status in [0, 401, 503, 200] {
            var attempts = 0
            StubURLProtocol.requestHandler = { request in
                attempts += 1
                XCTAssertEqual(request.url?.path, "/v1/session/refresh")
                if status == 0 { throw URLError(.notConnectedToInternet) }
                return (HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: nil, headerFields: nil)!, Data())
            }
            do {
                _ = try await renewableClient(store).translate(TranslationRequest(text: "hello"))
                XCTFail("Expected renewal failure")
            } catch {
                if status == 0 { XCTAssertEqual(error as? TranslationClientError, .offline) }
            }
            XCTAssertEqual(attempts, 1)
            XCTAssertEqual(store.value, original)
            XCTAssertEqual(store.replacements, 0)
        }
    }

    func testRemovedSessionCannotBeRestoredByLateRefresh() async throws {
        let store = TestSessionStore()
        try legacy(store)
        StubURLProtocol.requestHandler = { request in
            XCTAssertEqual(request.url?.path, "/v1/session/refresh")
            store.value = nil
            let body = #"{"access_token":"a1.new","refresh_token":"r1.new","expires_in":86400,"refresh_expires_in":7776000}"#
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, Data(body.utf8))
        }
        do {
            _ = try await renewableClient(store).translate(TranslationRequest(text: "Xin chào"))
            XCTFail("A removed session cannot be revived")
        } catch {
            XCTAssertNil(store.value)
        }
    }

    func testSessionKeychainFallsThroughUnentitledAppGroupToSharedKeychainGroup() throws {
        let backend = MockKeychainBackend(entitledGroups: ["ABCDE12345.com.transkeyai.shared"])
        let keychain = SessionKeychain(
            backend: backend,
            candidateAccessGroups: ["group.com.transkeyai.shared", "ABCDE12345.com.transkeyai.shared"]
        )
        let first = try XCTUnwrap(
            MobileSession(
                baseURL: baseURL,
                access: "a1.first",
                refresh: "r1.first",
                key: Data(repeating: 1, count: 32),
                renewAfter: Date().addingTimeInterval(3600)
            )
        )
        let second = try XCTUnwrap(
            MobileSession(
                baseURL: baseURL,
                access: "a1.second",
                refresh: "r1.second",
                key: Data(repeating: 1, count: 32),
                renewAfter: Date().addingTimeInterval(7200)
            )
        )

        XCTAssertEqual(
            keychain.saveWithResult(first),
            .saved(accessGroup: "ABCDE12345.com.transkeyai.shared", isSharedWithKeyboard: true)
        )
        let loaded = try XCTUnwrap(keychain.loadEntry())
        XCTAssertEqual(loaded.session, first)
        XCTAssertEqual(loaded.accessGroup, "ABCDE12345.com.transkeyai.shared")
        XCTAssertTrue(loaded.isSharedWithKeyboard)

        XCTAssertTrue(keychain.replace(first, with: second))
        XCTAssertEqual(keychain.load(), second)

        XCTAssertTrue(keychain.remove())
        XCTAssertNil(keychain.load())
        XCTAssertFalse(keychain.replace(second, with: first))
    }

    func testSessionKeychainFallsBackToPrivateKeychainWhenNoSharedGroupIsEntitled() throws {
        let backend = MockKeychainBackend(entitledGroups: [])
        let keychain = SessionKeychain(
            backend: backend,
            candidateAccessGroups: ["group.com.transkeyai.shared"]
        )
        let session = try XCTUnwrap(
            MobileSession(
                baseURL: baseURL,
                access: "a1.private",
                refresh: "r1.private",
                key: Data(repeating: 2, count: 32),
                renewAfter: Date().addingTimeInterval(3600)
            )
        )

        XCTAssertEqual(
            keychain.saveWithResult(session),
            .saved(accessGroup: nil, isSharedWithKeyboard: false)
        )
        let loaded = try XCTUnwrap(keychain.loadEntry())
        XCTAssertEqual(loaded.session, session)
        XCTAssertNil(loaded.accessGroup)
        XCTAssertFalse(loaded.isSharedWithKeyboard)
        XCTAssertTrue(keychain.remove())
        XCTAssertNil(keychain.load())
    }

    func testDifferentResponseTargetIsRejected() async {
        StubURLProtocol.requestHandler = { request in
            let body = #"{"success":true,"translated_text":"Hello","source_language":"vi","target_language":"en"}"#
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, Data(body.utf8))
        }
        do {
            let client = TranslationAPIClient(baseURL: baseURL, session: session)
            _ = try await client.translate(TranslationRequest(text: "Xin chào", targetLanguage: .japanese))
            XCTFail("Unexpected target should not be displayed")
        } catch {
            XCTAssertEqual(error as? TranslationClientError, .invalidResponse)
        }
    }

    func testPrivateSessionOnlyUsesExactHTTPSBackend() async throws {
        let token = "tk_" + String(repeating: "x", count: 43)
        let saved = MobileSession(baseURL: baseURL, token: token)
        XCTAssertNil(saved?.authorization(for: URL(string: "https://other.test")!))
        XCTAssertNil(saved?.authorization(for: URL(string: "https://api.transkeyai.test/other")!))
        XCTAssertNil(MobileSession(baseURL: URL(string: "http://api.test")!, token: token))
        XCTAssertNil(MobileSession(baseURL: baseURL, token: "not-a-session"))
        StubURLProtocol.requestHandler = { request in
            XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer " + token)
            let body = #"{"success":true,"translated_text":"你好","source_language":"vi","target_language":"zh-CN"}"#
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, Data(body.utf8))
        }
        let client = TranslationAPIClient(baseURL: baseURL, session: session, mobileSession: saved)
        _ = try await client.translate(TranslationRequest(text: "Xin chào"))
    }

    private var session: URLSession!
    private let baseURL = URL(string: "https://api.transkeyai.test")!

    override func setUp() {
        super.setUp()
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [StubURLProtocol.self]
        session = URLSession(configuration: config)
    }

    override func tearDown() {
        StubURLProtocol.requestHandler = nil
        session = nil
        super.tearDown()
    }

    func testSuccessfulTranslation() async throws {
        StubURLProtocol.requestHandler = { request in
            XCTAssertEqual(request.url?.absoluteString, "https://api.transkeyai.test/v1/translate")
            XCTAssertEqual(request.httpMethod, "POST")
            let body = """
            {"success":true,"translated_text":"你好，你想和我组队吗？","source_language":"vi","target_language":"zh-CN"}
            """.data(using: .utf8)!
            let response = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!
            return (response, body)
        }

        let client = TranslationAPIClient(baseURL: baseURL, session: session)
        let result = try await client.translate(
            TranslationRequest(text: "Xin chào, bạn có muốn lập đội cùng tôi không?")
        )

        XCTAssertEqual(result.translatedText, "你好，你想和我组队吗？")
        XCTAssertEqual(result.targetLanguage, .simplifiedChinese)
    }

    func testEmptyInputRejectedBeforeNetwork() async {
        let client = TranslationAPIClient(baseURL: baseURL, session: session)
        do {
            _ = try await client.translate(TranslationRequest(text: "   \n "))
            XCTFail("Expected emptyInput error")
        } catch let error as TranslationClientError {
            XCTAssertEqual(error, .emptyInput)
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }

    func testRateLimitMapsRetryAfterHeader() async {
        StubURLProtocol.requestHandler = { request in
            let response = HTTPURLResponse(
                url: request.url!,
                statusCode: 429,
                httpVersion: nil,
                headerFields: ["Retry-After": "30"]
            )!
            return (response, Data())
        }

        let client = TranslationAPIClient(baseURL: baseURL, session: session)
        do {
            _ = try await client.translate(TranslationRequest(text: "Xin chào"))
            XCTFail("Expected rateLimited error")
        } catch let error as TranslationClientError {
            XCTAssertEqual(error, .rateLimited(retryAfterSeconds: 30))
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }

    func testOfflineURLErrorMapsToOffline() async {
        StubURLProtocol.requestHandler = { _ in
            throw URLError(.notConnectedToInternet)
        }

        let client = TranslationAPIClient(baseURL: baseURL, session: session)
        do {
            _ = try await client.translate(TranslationRequest(text: "Xin chào"))
            XCTFail("Expected offline error")
        } catch let error as TranslationClientError {
            XCTAssertEqual(error, .offline)
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }

    func testTimeoutMapsToTimedOut() async {
        StubURLProtocol.requestHandler = { _ in
            throw URLError(.timedOut)
        }

        let client = TranslationAPIClient(baseURL: baseURL, session: session)
        do {
            _ = try await client.translate(TranslationRequest(text: "Xin chào"))
            XCTFail("Expected timedOut error")
        } catch let error as TranslationClientError {
            XCTAssertEqual(error, .timedOut)
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }

    func testMockClientReturnsSimplifiedAndTraditionalChinese() async throws {
        let mock = MockTranslationClient(simulatedDelayMilliseconds: 0)

        let simplified = try await mock.translate(
            TranslationRequest(
                text: "Xin chào, bạn có muốn lập đội cùng tôi không?",
                targetLanguage: .simplifiedChinese
            )
        )
        XCTAssertEqual(simplified.translatedText, "你好，你想和我组队吗？")

        let traditional = try await mock.translate(
            TranslationRequest(
                text: "Xin chào, bạn có muốn lập đội cùng tôi không?",
                targetLanguage: .traditionalChinese
            )
        )
        XCTAssertEqual(traditional.translatedText, "你好，你想和我組隊嗎？")
    }

    func testExtensionSafeSessionUsesEphemeralZeroCacheConfiguration() {
        let config = TranslationAPIClient.makeExtensionSafeConfiguration(timeout: 20)
        XCTAssertNil(config.urlCache)
        XCTAssertNil(config.httpCookieStorage)
        XCTAssertFalse(config.httpShouldSetCookies)
        XCTAssertFalse(config.waitsForConnectivity)
        XCTAssertEqual(config.timeoutIntervalForRequest, 20)
    }

    func testTaiwanGamingRequestEncodesZhTWAndDecodesLiveProviderMetadata() async throws {
        StubURLProtocol.requestHandler = { request in
            if let body = request.httpBody,
               let json = try? JSONSerialization.jsonObject(with: body) as? [String: Any] {
                XCTAssertEqual(json["source_language"] as? String, "vi")
                XCTAssertEqual(json["target_language"] as? String, "zh-TW")
                XCTAssertEqual(json["tone"] as? String, "gaming")
            }
            let payload = """
            {"success":true,"translated_text":"集中吃龍，別單走！","source_language":"vi","target_language":"zh-TW","request_id":"req-tw-1","provider":"gemini","is_mock":false}
            """.data(using: .utf8)!
            let response = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!
            return (response, payload)
        }

        let client = TranslationAPIClient(baseURL: baseURL, session: session)
        let result = try await client.translate(
            TranslationRequest(
                text: "Tập trung ăn rồng, đừng đi lẻ!",
                sourceLanguage: .vietnamese,
                targetLanguage: .traditionalChinese,
                tone: .gaming
            )
        )

        XCTAssertEqual(result.translatedText, "集中吃龍，別單走！")
        XCTAssertEqual(result.targetLanguage, .traditionalChinese)
        XCTAssertEqual(result.provider, "gemini")
        XCTAssertEqual(result.isMock, false)
        XCTAssertEqual(result.requestId, "req-tw-1")
    }

    func testBackendErrorStatusesAndUnreachableHostMapping() async {
        // 503 Service Unavailable
        StubURLProtocol.requestHandler = { request in
            let body = """
            {"success":false,"request_id":"req-503","error":{"code":"TRANSLATION_SERVICE_UNAVAILABLE","message":"Translation service is currently unavailable."}}
            """.data(using: .utf8)!
            let response = HTTPURLResponse(url: request.url!, statusCode: 503, httpVersion: nil, headerFields: nil)!
            return (response, body)
        }
        let client = TranslationAPIClient(baseURL: baseURL, session: session)
        do {
            _ = try await client.translate(TranslationRequest(text: "Xin chào"))
            XCTFail("Expected serviceUnavailable")
        } catch let error as TranslationClientError {
            XCTAssertEqual(error, .serviceUnavailable(message: "Translation service is currently unavailable."))
        } catch {
            XCTFail("Unexpected error: \(error)")
        }

        // 504 Provider Timeout
        StubURLProtocol.requestHandler = { request in
            let response = HTTPURLResponse(url: request.url!, statusCode: 504, httpVersion: nil, headerFields: nil)!
            return (response, Data())
        }
        do {
            _ = try await client.translate(TranslationRequest(text: "Xin chào"))
            XCTFail("Expected timedOut")
        } catch let error as TranslationClientError {
            XCTAssertEqual(error, .timedOut)
        } catch {
            XCTFail("Unexpected error: \(error)")
        }

        // Unreachable host -> backendUnreachable
        StubURLProtocol.requestHandler = { _ in
            throw URLError(.cannotConnectToHost)
        }
        do {
            _ = try await client.translate(TranslationRequest(text: "Xin chào"))
            XCTFail("Expected backendUnreachable")
        } catch let error as TranslationClientError {
            XCTAssertEqual(error, .backendUnreachable)
        } catch {
            XCTFail("Unexpected error: \(error)")
        }

        // Oversized input rejected client-side without hitting network
        StubURLProtocol.requestHandler = { _ in
            XCTFail("Oversized input must not hit network")
            throw URLError(.cancelled)
        }
        do {
            _ = try await client.translate(
                TranslationRequest(text: String(repeating: "a", count: AppGroupConfig.maxTranslationCharacters + 1))
            )
            XCTFail("Expected inputTooLong")
        } catch let error as TranslationClientError {
            XCTAssertEqual(error, .inputTooLong(maxCharacters: AppGroupConfig.maxTranslationCharacters))
        } catch {
            XCTFail("Unexpected error: \(error)")
        }

        // Empty translated_text -> invalidResponse
        StubURLProtocol.requestHandler = { request in
            let body = """
            {"success":true,"translated_text":"   ","source_language":"vi","target_language":"zh-TW"}
            """.data(using: .utf8)!
            let response = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!
            return (response, body)
        }
        do {
            _ = try await client.translate(TranslationRequest(text: "Xin chào"))
            XCTFail("Expected invalidResponse")
        } catch let error as TranslationClientError {
            XCTAssertEqual(error, .invalidResponse)
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }
}
