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
        XCTAssertNil(decoded.requestId)
        XCTAssertNil(decoded.isMock)
    }

    func testDecodesMilestone4BackendSuccessAndErrorEnvelopes() throws {
        let successRaw = """
        {
          "success": true,
          "translated_text": "你好，你想和我组队吗？",
          "source_language": "vi",
          "target_language": "zh-CN",
          "request_id": "550e8400-e29b-41d4-a716-446655440000",
          "provider": "mock",
          "is_mock": true
        }
        """.data(using: .utf8)!

        let success = try JSONDecoder().decode(TranslationResponse.self, from: successRaw)
        XCTAssertEqual(success.translatedText, "你好，你想和我组队吗？")
        XCTAssertEqual(success.requestId, "550e8400-e29b-41d4-a716-446655440000")
        XCTAssertEqual(success.provider, "mock")
        XCTAssertEqual(success.isMock, true)

        let errorRaw = """
        {
          "success": false,
          "request_id": "550e8400-e29b-41d4-a716-446655440000",
          "error": {
            "code": "TRANSLATION_SERVICE_UNAVAILABLE",
            "message": "Translation service is currently unavailable."
          }
        }
        """.data(using: .utf8)!

        let envelope = try JSONDecoder().decode(TranslationAPIErrorEnvelope.self, from: errorRaw)
        XCTAssertFalse(envelope.success)
        XCTAssertEqual(envelope.requestId, "550e8400-e29b-41d4-a716-446655440000")
        XCTAssertEqual(envelope.error.code, "TRANSLATION_SERVICE_UNAVAILABLE")
    }

    func testSettingsURLValidationAndSecurityWarning() {
        var settings = TransKeySettings(backendBaseURL: "https://translate.transkey.dev")
        XCTAssertNotNil(settings.normalizedBackendURL)
        XCTAssertFalse(settings.isUsingInsecureNonLocalURL)
        XCTAssertTrue(settings.isConfiguredBackendEndpoint)

        // Default placeholder example.com must not be treated as a configured production endpoint
        let defaultSettings = TransKeySettings()
        XCTAssertNotNil(defaultSettings.normalizedBackendURL)
        XCTAssertFalse(defaultSettings.isConfiguredBackendEndpoint)

        settings.backendBaseURL = "http://localhost:3000"
        XCTAssertNotNil(settings.normalizedBackendURL)
        XCTAssertFalse(settings.isUsingInsecureNonLocalURL)
        XCTAssertTrue(settings.isConfiguredBackendEndpoint)

        settings.backendBaseURL = "http://api.transkey.dev"
        XCTAssertNotNil(settings.normalizedBackendURL)
        XCTAssertTrue(settings.isUsingInsecureNonLocalURL)
        XCTAssertTrue(settings.isConfiguredBackendEndpoint)

        settings.backendBaseURL = "not a url"
        XCTAssertNil(settings.normalizedBackendURL)
        XCTAssertFalse(settings.isConfiguredBackendEndpoint)
    }

    func testBuildTimeStagingURLAndDefaultEnvironmentResolution() {
        XCTAssertEqual(
            AppGroupConfig.resolveConfiguredStagingURL(infoValue: "https://staging.transkey.dev"),
            "https://staging.transkey.dev"
        )
        // Must reject insecure HTTP and unexpanded Xcode variables for staging
        XCTAssertEqual(
            AppGroupConfig.resolveConfiguredStagingURL(infoValue: "http://staging.transkey.dev"),
            AppGroupConfig.fallbackStagingBackendURL
        )
        XCTAssertEqual(
            AppGroupConfig.resolveConfiguredStagingURL(infoValue: "$(TRANSKEY_STAGING_BACKEND_URL)"),
            AppGroupConfig.fallbackStagingBackendURL
        )
        XCTAssertEqual(
            AppGroupConfig.resolveConfiguredStagingURL(infoValue: nil),
            AppGroupConfig.fallbackStagingBackendURL
        )

        XCTAssertEqual(AppGroupConfig.resolveDefaultEnvironment(infoValue: "staging"), .staging)
        XCTAssertEqual(AppGroupConfig.resolveDefaultEnvironment(infoValue: "development"), .development)
        XCTAssertEqual(AppGroupConfig.resolveDefaultEnvironment(infoValue: "$(TRANSKEY_DEFAULT_ENVIRONMENT)"), .production)
        XCTAssertEqual(AppGroupConfig.resolveDefaultEnvironment(infoValue: nil), .production)
    }

    func testTranslationStatePreservesOriginalTextAcrossAllStates() {
        let idle = TranslationState.idle
        XCTAssertFalse(idle.isPanelVisible)
        XCTAssertNil(idle.preservedOriginalText)
        XCTAssertFalse(idle.canRetry)

        let editing = TranslationState.editing(sourceText: "Xin chào", staleTranslation: nil)
        XCTAssertTrue(editing.isPanelVisible)
        XCTAssertEqual(editing.preservedOriginalText, "Xin chào")

        let translating = TranslationState.translating(sourceText: "Xin chào")
        XCTAssertTrue(translating.isTranslating)
        XCTAssertEqual(translating.preservedOriginalText, "Xin chào")

        let translated = TranslationState.translated(
            TranslationResultSnapshot(
                sourceText: "Xin chào",
                translatedText: "你好",
                targetLanguage: .simplifiedChinese,
                isMockResult: true
            )
        )
        XCTAssertEqual(translated.preservedOriginalText, "Xin chào")
        XCTAssertEqual(translated.translatedText, "你好")
        XCTAssertTrue(translated.canRetry)

        let failed = TranslationState.translationFailed(sourceText: "Đợi tôi", message: "Timeout")
        XCTAssertTrue(failed.isPanelVisible)
        XCTAssertEqual(failed.preservedOriginalText, "Đợi tôi")
        XCTAssertTrue(failed.canRetry)

        let offline = TranslationState.unavailable(sourceText: "Đợi tôi", reason: .offline)
        XCTAssertTrue(offline.isPanelVisible)
        XCTAssertEqual(offline.preservedOriginalText, "Đợi tôi")
        XCTAssertTrue(offline.canRetry)

        let secure = TranslationState.unavailable(sourceText: nil, reason: .secureTextEntry)
        XCTAssertNil(secure.preservedOriginalText)
        XCTAssertFalse(secure.canRetry)
    }

    func testMultiLanguageTargetEncodingDecodingAndCycling() throws {
        XCTAssertEqual(TargetLanguage.allCases.count, 12)
        XCTAssertEqual(TargetLanguage.simplifiedChinese.toggled(), .traditionalChinese)
        XCTAssertEqual(TargetLanguage.traditionalChinese.toggled(), .english)
        XCTAssertEqual(TargetLanguage.russian.toggled(), .simplifiedChinese)

        for language in TargetLanguage.allCases {
            let req = TranslationRequest(text: "Xin chào", targetLanguage: language, tone: .natural)
            let data = try JSONEncoder().encode(req)
            let decoded = try JSONDecoder().decode(TranslationRequest.self, from: data)
            XCTAssertEqual(decoded.targetLanguage, language)
            XCTAssertFalse(language.shortCode.isEmpty)
            XCTAssertFalse(language.displayName.isEmpty)
            XCTAssertFalse(QuickCallout.presets(for: language).isEmpty)
        }
    }

    func testKeyboardSizePresetAndBackwardCompatibleSettingsDecoding() throws {
        let compact = TranslationLayoutMetrics.metrics(for: .normal, isCompactHeight: false, sizePreset: .compact)
        let standard = TranslationLayoutMetrics.metrics(for: .normal, isCompactHeight: false, sizePreset: .standard)
        let comfortable = TranslationLayoutMetrics.metrics(for: .normal, isCompactHeight: false, sizePreset: .comfortable)
        XCTAssertLessThan(compact.keyboardRowsHeight, standard.keyboardRowsHeight)
        XCTAssertGreaterThan(comfortable.keyboardRowsHeight, standard.keyboardRowsHeight)

        let legacyJSON = """
        {
          "targetLanguage": "zh-TW",
          "tone": "gaming",
          "telexEnabled": true,
          "autoCapitalize": true
        }
        """.data(using: .utf8)!

        let decoded = try JSONDecoder().decode(TransKeySettings.self, from: legacyJSON)
        XCTAssertEqual(decoded.targetLanguage, .traditionalChinese)
        XCTAssertTrue(decoded.hapticFeedbackEnabled)
        XCTAssertEqual(decoded.keyboardSizePreset, .standard)
        XCTAssertTrue(decoded.showQuickCallouts)
    }
}
