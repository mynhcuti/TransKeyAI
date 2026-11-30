import Foundation

/// Deterministic offline mock translation client for Milestone 3 UI verification
/// and sandbox testing when no backend server is configured.
public struct MockTranslationClient: TranslationClientProtocol, Sendable {
    private let simulatedDelayNanoseconds: UInt64

    private static let simplifiedDictionary: [String: String] = [
        "xin chào, bạn có muốn lập đội cùng tôi không?": "你好，你想和我组队吗？",
        "xin chào, bạn khỏe không?": "你好，你好吗？",
        "xin chào": "你好",
        "cảm ơn bạn": "谢谢你",
        "cảm ơn": "谢谢",
        "đi mid đi": "去中路吧",
        "tập trung đánh boss": "集中打Boss",
        "đợi tôi một chút": "等我一下",
        "đừng vào vội, chờ team": "别急着上，等队友",
        "chơi hay lắm": "打得真好",
        "lập đội không?": "组队吗？",
    ]

    private static let traditionalDictionary: [String: String] = [
        "xin chào, bạn có muốn lập đội cùng tôi không?": "你好，你想和我組隊嗎？",
        "xin chào, bạn khỏe không?": "你好，你好嗎？",
        "xin chào": "你好",
        "cảm ơn bạn": "謝謝你",
        "cảm ơn": "謝謝",
        "đi mid đi": "去中路吧",
        "tập trung đánh boss": "集中打Boss",
        "đợi tôi một chút": "等我一下",
        "đừng vào vội, chờ team": "別急著上，等隊友",
        "chơi hay lắm": "打得真好",
        "lập đội không?": "組隊嗎？",
    ]

    public init(simulatedDelayMilliseconds: UInt64 = 250) {
        self.simulatedDelayNanoseconds = simulatedDelayMilliseconds * 1_000_000
    }

    public func translate(_ request: TranslationRequest) async throws -> TranslationResponse {
        let trimmed = request.text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            throw TranslationClientError.emptyInput
        }

        if simulatedDelayNanoseconds > 0 {
            try await Task.sleep(nanoseconds: simulatedDelayNanoseconds)
        }

        let normalized = trimmed.lowercased()
        let dictionary = request.targetLanguage == .traditionalChinese
            ? Self.traditionalDictionary
            : Self.simplifiedDictionary

        let translated: String
        if let exact = dictionary[normalized] {
            translated = exact
        } else {
            let prefix = request.targetLanguage == .traditionalChinese ? "[模擬繁中] " : "[模拟简中] "
            translated = prefix + trimmed
        }

        return TranslationResponse(
            success: true,
            translatedText: translated,
            sourceLanguage: request.sourceLanguage,
            targetLanguage: request.targetLanguage
        )
    }
}
