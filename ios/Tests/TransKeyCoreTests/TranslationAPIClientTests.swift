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
}
