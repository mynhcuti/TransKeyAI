import Foundation

/// HTTPS client that communicates with the TransKey AI backend (`POST /v1/translate`).
/// Uses an ephemeral URLSession by default (no disk cache, no cookies, low memory footprint)
/// suited for iOS Custom Keyboard Extensions, and never embeds third-party AI provider credentials.
public final class TranslationAPIClient: TranslationClientProtocol, @unchecked Sendable {
    private let mobileSession: MobileSession?
    private let baseURL: URL
    private let session: URLSession
    private let timeout: TimeInterval
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    public static func makeExtensionSafeConfiguration(
        timeout: TimeInterval = AppGroupConfig.requestTimeoutSeconds
    ) -> URLSessionConfiguration {
        let config = URLSessionConfiguration.ephemeral
        config.urlCache = nil
        config.requestCachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        config.httpCookieStorage = nil
        config.httpShouldSetCookies = false
        config.urlCredentialStorage = nil
        config.waitsForConnectivity = false
        config.timeoutIntervalForRequest = timeout
        config.timeoutIntervalForResource = timeout + 5
        return config
    }

    public init(
        baseURL: URL,
        session: URLSession? = nil,
        timeout: TimeInterval = AppGroupConfig.requestTimeoutSeconds,
        mobileSession: MobileSession? = nil
    ) {
        self.mobileSession = mobileSession
        self.baseURL = baseURL
        self.timeout = timeout
        self.session = session ?? URLSession(configuration: Self.makeExtensionSafeConfiguration(timeout: timeout))
    }

    public func translate(_ request: TranslationRequest) async throws -> TranslationResponse {
        let trimmed = request.text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            throw TranslationClientError.emptyInput
        }
        guard trimmed.count <= AppGroupConfig.maxTranslationCharacters else {
            throw TranslationClientError.inputTooLong(maxCharacters: AppGroupConfig.maxTranslationCharacters)
        }

        let endpoint = baseURL
            .appendingPathComponent("v1")
            .appendingPathComponent("translate")

        var urlRequest = URLRequest(url: endpoint)
        urlRequest.httpMethod = "POST"
        urlRequest.timeoutInterval = timeout
        urlRequest.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        urlRequest.setValue("application/json", forHTTPHeaderField: "Accept")

        if let header = mobileSession?.authorization(for: baseURL) {
            urlRequest.setValue(header, forHTTPHeaderField: "Authorization")
        }

        let sanitizedRequest = TranslationRequest(
            text: trimmed,
            sourceLanguage: request.sourceLanguage,
            targetLanguage: request.targetLanguage,
            tone: request.tone
        )
        urlRequest.httpBody = try encoder.encode(sanitizedRequest)

        let data = try await execute(urlRequest)
        guard let decoded = try? decoder.decode(TranslationResponse.self, from: data),
              decoded.success, decoded.targetLanguage == request.targetLanguage,
              !decoded.translatedText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw TranslationClientError.invalidResponse
        }

        return decoded
    }

    /// The renewal request never includes the user's text.
    public func exchange(credential: String, publicKey: String, stamp: String, signature: String) async throws -> Data {
        guard baseURL.scheme?.lowercased() == "https" else { throw TranslationClientError.invalidEndpointURL }
        let url = baseURL.appendingPathComponent("v1/session/refresh")
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalAndRemoteCacheData, timeoutInterval: timeout)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("Bearer " + credential, forHTTPHeaderField: "Authorization")
        request.setValue(publicKey, forHTTPHeaderField: "X-Device-Key")
        request.setValue(stamp, forHTTPHeaderField: "X-Device-Stamp")
        request.setValue(signature, forHTTPHeaderField: "X-Device-Signature")
        return try await execute(request)
    }

    private func execute(_ urlRequest: URLRequest) async throws -> Data {
        guard !Task.isCancelled else { throw TranslationClientError.cancelled }
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: urlRequest, delegate: RejectTranslationRedirects())
        } catch is CancellationError {
            throw TranslationClientError.cancelled
        } catch let urlError as URLError {
            throw mapURLError(urlError)
        } catch {
            throw TranslationClientError.networkFailure("Unable to complete translation request.")
        }

        guard let httpResponse = response as? HTTPURLResponse else {
            throw TranslationClientError.invalidResponse
        }

        if httpResponse.statusCode == 429 {
            let retryAfter = httpResponse.value(forHTTPHeaderField: "Retry-After").flatMap(Int.init)
            throw TranslationClientError.rateLimited(retryAfterSeconds: retryAfter)
        }

        if httpResponse.statusCode == 504 {
            throw TranslationClientError.timedOut
        }

        guard (200...299).contains(httpResponse.statusCode) else {
            let envelope = try? decoder.decode(TranslationAPIErrorEnvelope.self, from: data)
            let serverMessage = envelope?.error.message ?? HTTPURLResponse.localizedString(forStatusCode: httpResponse.statusCode)

            if httpResponse.statusCode == 503 {
                throw TranslationClientError.serviceUnavailable(message: serverMessage)
            }
            if envelope?.error.code == "PROVIDER_TIMEOUT" {
                throw TranslationClientError.timedOut
            }
            throw TranslationClientError.serverError(
                statusCode: httpResponse.statusCode,
                message: serverMessage
            )
        }

        return data
    }

    private func mapURLError(_ error: URLError) -> TranslationClientError {
        switch error.code {
        case .notConnectedToInternet, .networkConnectionLost, .dataNotAllowed:
            return .offline
        case .cannotFindHost, .cannotConnectToHost, .dnsLookupFailed:
            return .backendUnreachable
        case .timedOut:
            return .timedOut
        case .cancelled:
            return .cancelled
        default:
            return .networkFailure("Network request failed. Please try again.")
        }
    }
}

// Neither the message body nor a session credential may follow a redirect.
private final class RejectTranslationRedirects: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask,
                    willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest,
                    completionHandler: @escaping @Sendable (URLRequest?) -> Void) {
        completionHandler(nil)
    }
}
