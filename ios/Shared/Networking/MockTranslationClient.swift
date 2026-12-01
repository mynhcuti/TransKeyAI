import Foundation

/// Deterministic offline mock translation client clearly labeled as a development/test fixture
/// for Milestone 3 UI/UX verification and sandbox testing without a production AI backend.
/// Never represents production AI translation output.
public struct MockTranslationClient: TranslationClientProtocol, Sendable {
    public static let isDevelopmentMock: Bool = true
    public static let mockDisplayBadge: String = "Mock Preview"

    private let simulatedDelayNanoseconds: UInt64
    private let forcedError: TranslationClientError?

    private static let simplifiedDictionary: [String: String] = [
        "xin chào, bạn có muốn lập đội cùng tôi không?": "你好，你想和我组队吗？",
        "xin chào, bạn khỏe không?": "你好，你好吗？",
        "xin chào": "你好",
        "cảm ơn bạn": "谢谢你",
        "cảm ơn": "谢谢",
        "đi mid đi": "去中路吧",
        "đi mid đi, tôi hỗ trợ": "去中路吧，我来支援",
        "tập trung đánh boss": "集中打Boss",
        "đợi tôi một chút": "等我一下",
        "đừng vào vội, chờ team": "别急着上，等队友",
        "chơi hay lắm": "打得真好",
        "lập đội không?": "组队吗？",
        "rút lui thôi": "撤退吧",
        "hỗ trợ đường dưới": "支援下路",
    ]

    private static let traditionalDictionary: [String: String] = [
        "xin chào, bạn có muốn lập đội cùng tôi không?": "你好，你想和我組隊嗎？",
        "xin chào, bạn khỏe không?": "你好，你好嗎？",
        "xin chào": "你好",
        "cảm ơn bạn": "謝謝你",
        "cảm ơn": "謝謝",
        "đi mid đi": "去中路吧",
        "đi mid đi, tôi hỗ trợ": "去中路吧，我來支援",
        "tập trung đánh boss": "集中打Boss",
        "đợi tôi một chút": "等我一下",
        "đừng vào vội, chờ team": "別急著上，等隊友",
        "chơi hay lắm": "打得真好",
        "lập đội không?": "組隊嗎？",
        "rút lui thôi": "撤退吧",
        "hỗ trợ đường dưới": "支援下路",
    ]

    private static let englishDictionary: [String: String] = [
        "xin chào": "Hello",
        "cảm ơn": "Thank you",
        "cảm ơn bạn": "Thank you",
        "đi mid đi": "Go mid",
        "tập trung đánh boss": "Focus on the boss",
        "đợi tôi một chút": "Wait a moment",
        "chơi hay lắm": "Well played!",
    ]

    private static let japaneseDictionary: [String: String] = [
        "xin chào": "こんにちは",
        "cảm ơn": "ありがとう",
        "tập trung đánh boss": "ボスに集中して",
        "đợi tôi một chút": "ちょっと待って",
    ]

    private static let koreanDictionary: [String: String] = [
        "xin chào": "안녕하세요",
        "cảm ơn": "감사합니다",
        "tập trung đánh boss": "보스에 집중해",
        "đợi tôi một chút": "잠깐만 기다려줘",
    ]

    public init(
        simulatedDelayMilliseconds: UInt64 = 250,
        forcedError: TranslationClientError? = nil
    ) {
        self.simulatedDelayNanoseconds = simulatedDelayMilliseconds * 1_000_000
        self.forcedError = forcedError
    }

    public func translate(_ request: TranslationRequest) async throws -> TranslationResponse {
        let trimmed = request.text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            throw TranslationClientError.emptyInput
        }
        guard trimmed.count <= AppGroupConfig.maxTranslationCharacters else {
            throw TranslationClientError.inputTooLong(maxCharacters: AppGroupConfig.maxTranslationCharacters)
        }

        if simulatedDelayNanoseconds > 0 {
            try await Task.sleep(nanoseconds: simulatedDelayNanoseconds)
        }

        if let forcedError {
            throw forcedError
        }

        let dictionary: [String: String]
        let fallbackPrefix: String
        switch request.targetLanguage {
        case .simplifiedChinese:
            dictionary = Self.simplifiedDictionary
            fallbackPrefix = "[模拟简中] "
        case .traditionalChinese:
            dictionary = Self.traditionalDictionary
            fallbackPrefix = "[模擬繁中] "
        case .english:
            dictionary = Self.englishDictionary
            fallbackPrefix = "[MOCK EN] "
        case .japanese:
            dictionary = Self.japaneseDictionary
            fallbackPrefix = "[MOCK JA] "
        case .korean:
            dictionary = Self.koreanDictionary
            fallbackPrefix = "[MOCK KO] "
        default:
            dictionary = [:]
            fallbackPrefix = "[MOCK \(request.targetLanguage.compactCode)] "
        }

        let lines = trimmed.components(separatedBy: .newlines)
        let translatedLines = lines.map { rawLine -> String in
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            guard !line.isEmpty else { return "" }
            if let exact = dictionary[line.lowercased()] {
                return exact
            }
            return fallbackPrefix + line
        }

        return TranslationResponse(
            success: true,
            translatedText: translatedLines.joined(separator: "\n"),
            sourceLanguage: request.sourceLanguage,
            targetLanguage: request.targetLanguage
        )
    }
}
