import XCTest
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

final class TranslationAPIClientTests: XCTestCase {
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
