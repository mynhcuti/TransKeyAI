import XCTest
@testable import TransKeyCore

final class TranslationModelsTests: XCTestCase {
    func testTranslationRequestEncodesSnakeCaseKeys() throws {
        let request = TranslationRequest(
            text: "Xin chào, bạn khỏe không?",
            sourceLanguage: .vietnamese,
            targetLanguage: .simplifiedChinese,
            tone: .natural
        )

        let data = try JSONEncoder().encode(request)
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])

        XCTAssertEqual(json["text"] as? String, "Xin chào, bạn khỏe không?")
        XCTAssertEqual(json["source_language"] as? String, "vi")
        XCTAssertEqual(json["target_language"] as? String, "zh-CN")
        XCTAssertEqual(json["tone"] as? String, "natural")
    }

    func testTranslationResponseDecodesValidPayload() throws {
        let raw = """
        {
          "success": true,
          "translated_text": "你好，你好吗？",
          "source_language": "vi",
          "target_language": "zh-CN"
        }
        """.data(using: .utf8)!

        let decoded = try JSONDecoder().decode(TranslationResponse.self, from: raw)
        XCTAssertTrue(decoded.success)
        XCTAssertEqual(decoded.translatedText, "你好，你好吗？")
        XCTAssertEqual(decoded.sourceLanguage, .vietnamese)
        XCTAssertEqual(decoded.targetLanguage, .simplifiedChinese)
    }

    func testSettingsURLValidationAndSecurityWarning() {
        var settings = TransKeySettings(backendBaseURL: "https://translate.example.com")
        XCTAssertNotNil(settings.normalizedBackendURL)
        XCTAssertFalse(settings.isUsingInsecureNonLocalURL)

        settings.backendBaseURL = "http://localhost:3000"
        XCTAssertNotNil(settings.normalizedBackendURL)
        XCTAssertFalse(settings.isUsingInsecureNonLocalURL)

        settings.backendBaseURL = "http://api.example.com"
        XCTAssertNotNil(settings.normalizedBackendURL)
        XCTAssertTrue(settings.isUsingInsecureNonLocalURL)

        settings.backendBaseURL = "not a url"
        XCTAssertNil(settings.normalizedBackendURL)
    }

    func testTranslationStatePreservesOriginalText() {
        let failed = TranslationState.failed(original: "Đợi tôi", message: "Timeout")
        XCTAssertTrue(failed.isPanelVisible)
        XCTAssertEqual(failed.preservedOriginalText, "Đợi tôi")

        let offline = TranslationState.offline(original: "Đợi tôi")
        XCTAssertTrue(offline.isPanelVisible)
        XCTAssertEqual(offline.preservedOriginalText, "Đợi tôi")

        let idle = TranslationState.idle
        XCTAssertFalse(idle.isPanelVisible)
        XCTAssertNil(idle.preservedOriginalText)
    }
}
