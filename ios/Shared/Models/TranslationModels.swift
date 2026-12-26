import Foundation

public struct TranslationRequest: Codable, Equatable, Sendable {
    public let text: String
    public let sourceLanguage: SourceLanguage
    public let targetLanguage: TargetLanguage
    public let tone: TranslationTone

    public init(
        text: String,
        sourceLanguage: SourceLanguage = .vietnamese,
        targetLanguage: TargetLanguage = .simplifiedChinese,
        tone: TranslationTone = .natural
    ) {
        self.text = text
        self.sourceLanguage = sourceLanguage
        self.targetLanguage = targetLanguage
        self.tone = tone
    }

    enum CodingKeys: String, CodingKey {
        case text
        case sourceLanguage = "source_language"
        case targetLanguage = "target_language"
        case tone
    }
}

public struct TranslationResponse: Codable, Equatable, Sendable {
    public let success: Bool
    public let translatedText: String
    public let sourceLanguage: SourceLanguage
    public let targetLanguage: TargetLanguage
    public let requestId: String?
    public let provider: String?
    public let isMock: Bool?

    public init(
        success: Bool,
        translatedText: String,
        sourceLanguage: SourceLanguage,
        targetLanguage: TargetLanguage,
        requestId: String? = nil,
        provider: String? = nil,
        isMock: Bool? = nil
    ) {
        self.success = success
        self.translatedText = translatedText
        self.sourceLanguage = sourceLanguage
        self.targetLanguage = targetLanguage
        self.requestId = requestId
        self.provider = provider
        self.isMock = isMock
    }

    enum CodingKeys: String, CodingKey {
        case success
        case translatedText = "translated_text"
        case sourceLanguage = "source_language"
        case targetLanguage = "target_language"
        case requestId = "request_id"
        case provider
        case isMock = "is_mock"
    }
}

public struct TranslationAPIErrorEnvelope: Codable, Equatable, Sendable {
    public struct ErrorDetail: Codable, Equatable, Sendable {
        public let code: String
        public let message: String
    }

    public let success: Bool
    public let requestId: String?
    public let error: ErrorDetail

    enum CodingKeys: String, CodingKey {
        case success
        case requestId = "request_id"
        case error
    }
}

public enum TranslationClientError: Error, Equatable, LocalizedError, Sendable {
    case emptyInput
    case inputTooLong(maxCharacters: Int)
    case invalidEndpointURL
    case offline
    case backendUnreachable
    case serviceUnavailable(message: String)
    case timedOut
    case rateLimited(retryAfterSeconds: Int?)
    case serverError(statusCode: Int, message: String)
    case invalidResponse
    case cancelled
    case networkFailure(String)

    public var errorDescription: String? {
        switch self {
        case .emptyInput:
            return "Type Vietnamese text first before translating."
        case .inputTooLong(let max):
            return "Message exceeds the \(max)-character translation limit."
        case .invalidEndpointURL:
            return "Backend URL is invalid. Check TransKey AI Settings."
        case .offline:
            return "No internet connection. Your text is preserved — try again when online."
        case .backendUnreachable:
            return "Cannot reach the translation server. Check your backend URL or network and retry."
        case .serviceUnavailable(let message):
            return message.isEmpty
                ? "Translation service is temporarily unavailable. Please try again later."
                : message
        case .timedOut:
            return "Translation timed out. Tap Retry to try again."
        case .rateLimited(let seconds):
            if let seconds {
                return "Too many requests. Please wait \(seconds)s and retry."
            }
            return "Too many requests. Please wait a moment and retry."
        case .serverError(let statusCode, let message):
            if statusCode == 401 {
                return "Không xác thực được phiên. Kiểm tra ngày giờ và ghép nối lại ở Cài đặt → Cấu hình máy chủ nếu cần."
            }
            return message.isEmpty ? "Translation service returned an error." : message
        case .invalidResponse:
            return "Received an unexpected response from the translation server."
        case .cancelled:
            return "Translation cancelled."
        case .networkFailure(let detail):
            return detail.isEmpty ? "Network error while translating." : detail
        }
    }
}
