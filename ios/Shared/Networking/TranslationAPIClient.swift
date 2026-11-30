import Foundation

/// HTTPS client that communicates with the TransKey AI backend (`POST /v1/translate`).
/// Never embeds or transmits third-party AI provider credentials.
public final class TranslationAPIClient: TranslationClientProtocol, @unchecked Sendable {
    private let baseURL: URL
    private let session: URLSession
    private let timeout: TimeInterval
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    public init(
        baseURL: URL,
        session: URLSession = .shared,
        timeout: TimeInterval = AppGroupConfig.requestTimeoutSeconds
    ) {
        self.baseURL = baseURL
        self.session = session
        self.timeout = timeout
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
        urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        urlRequest.setValue("application/json", forHTTPHeaderField: "Accept")

        let sanitizedRequest = TranslationRequest(
            text: trimmed,
            sourceLanguage: request.sourceLanguage,
            targetLanguage: request.targetLanguage,
            tone: request.tone
        )
        urlRequest.httpBody = try encoder.encode(sanitizedRequest)

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: urlRequest)
        } catch is CancellationError {
            throw TranslationClientError.cancelled
        } catch let urlError as URLError {
            throw mapURLError(urlError)
        } catch {
            throw TranslationClientError.networkFailure(error.localizedDescription)
        }

        guard let httpResponse = response as? HTTPURLResponse else {
            throw TranslationClientError.invalidResponse
        }

        if httpResponse.statusCode == 429 {
            let retryAfter = httpResponse.value(forHTTPHeaderField: "Retry-After").flatMap(Int.init)
            throw TranslationClientError.rateLimited(retryAfterSeconds: retryAfter)
        }

        guard (200...299).contains(httpResponse.statusCode) else {
            if let envelope = try? decoder.decode(TranslationAPIErrorEnvelope.self, from: data) {
                throw TranslationClientError.serverError(
                    statusCode: httpResponse.statusCode,
                    message: envelope.error.message
                )
            }
            throw TranslationClientError.serverError(
                statusCode: httpResponse.statusCode,
                message: HTTPURLResponse.localizedString(forStatusCode: httpResponse.statusCode)
            )
        }

        guard let decoded = try? decoder.decode(TranslationResponse.self, from: data),
              decoded.success,
              !decoded.translatedText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw TranslationClientError.invalidResponse
        }

        return decoded
    }

    private func mapURLError(_ error: URLError) -> TranslationClientError {
        switch error.code {
        case .notConnectedToInternet, .networkConnectionLost, .dataNotAllowed:
            return .offline
        case .timedOut:
            return .timedOut
        case .cancelled:
            return .cancelled
        default:
            return .networkFailure(error.localizedDescription)
        }
    }
}
