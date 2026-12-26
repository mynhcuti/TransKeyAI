import XCTest
@testable import TransKeyCore

final class TranslationSessionStateMachineTests: XCTestCase {
    func testSwitchingTargetOrToneInvalidatesInFlightResults() {
        var machine = TranslationSessionStateMachine()
        _ = machine.beginTranslation(sourceText: "hello", availability: .available(isMock: true))
        machine.handleTargetLanguageChanged(.english)
        XCTAssertNil(machine.activeRequestID)
        _ = machine.beginTranslation(sourceText: "hello", availability: .available(isMock: true))
        machine.handleToneChanged(.polite)
        XCTAssertNil(machine.activeRequestID)
        XCTAssertFalse(machine.state.isTranslating)
    }

    func testInitialStateIsIdleInNormalMode() {
        let machine = TranslationSessionStateMachine()
        XCTAssertEqual(machine.mode, .normal)
        XCTAssertEqual(machine.state, .idle)
        XCTAssertEqual(machine.targetLanguage, .simplifiedChinese)
        XCTAssertNil(machine.activeRequestID)
        XCTAssertFalse(machine.canTranslate(currentSourceText: "", isSecureField: false))
        XCTAssertFalse(machine.canInsert())
        XCTAssertFalse(machine.canReplace(replacementPlan: .safe(deleteCount: 5)))
    }

    func testInputModificationTransitionsIdleToEditingAndBackToIdle() {
        var machine = TranslationSessionStateMachine()
        machine.handleInputChanged("Xin chào", isSecureField: false)

        XCTAssertEqual(machine.state, .editing(sourceText: "Xin chào", staleTranslation: nil))
        XCTAssertTrue(machine.canTranslate(currentSourceText: "Xin chào", isSecureField: false))

        machine.handleInputChanged("   ", isSecureField: false)
        XCTAssertEqual(machine.state, .idle)
        XCTAssertFalse(machine.canTranslate(currentSourceText: "   ", isSecureField: false))
    }

    func testExplicitTranslationRequestAndDuplicatePrevention() {
        var machine = TranslationSessionStateMachine()
        let firstID = UUID()
        let secondID = UUID()

        let emptyStart = machine.beginTranslation(
            sourceText: "   \n ",
            availability: .available(isMock: true),
            requestID: firstID
        )
        XCTAssertEqual(emptyStart, .ignoredEmptyInput)
        XCTAssertEqual(machine.state, .idle)

        let firstStart = machine.beginTranslation(
            sourceText: "Xin chào, bạn khỏe không?",
            availability: .available(isMock: true),
            requestID: firstID
        )
        XCTAssertEqual(
            firstStart,
            .started(
                requestID: firstID,
                sanitizedText: "Xin chào, bạn khỏe không?",
                targetLanguage: .simplifiedChinese,
                isMock: true
            )
        )
        XCTAssertEqual(machine.mode, .translation)
        XCTAssertEqual(machine.state, .translating(sourceText: "Xin chào, bạn khỏe không?"))
        XCTAssertFalse(machine.canTranslate(currentSourceText: "Xin chào, bạn khỏe không?", isSecureField: false))

        // Duplicate tap while translating must be ignored
        let duplicate = machine.beginTranslation(
            sourceText: "Xin chào, bạn khỏe không?",
            availability: .available(isMock: true),
            requestID: secondID
        )
        XCTAssertEqual(duplicate, .ignoredAlreadyTranslating)
        XCTAssertEqual(machine.activeRequestID, firstID)
    }

    func testTranslationSuccessInsertDeduplicationAndReplacePreconditions() {
        var machine = TranslationSessionStateMachine()
        let reqID = UUID()
        _ = machine.beginTranslation(sourceText: "Xin chào", availability: .available(isMock: true), requestID: reqID)

        let applied = machine.completeTranslation(
            requestID: reqID,
            translatedText: "你好",
            targetLanguage: .simplifiedChinese,
            isMockResult: true
        )
        XCTAssertTrue(applied)
        XCTAssertEqual(machine.state.translatedText, "你好")
        XCTAssertTrue(machine.canInsert())
        XCTAssertTrue(machine.canReplace(replacementPlan: .safe(deleteCount: 8)))
        XCTAssertFalse(machine.canReplace(replacementPlan: .unsafe(reason: "Cursor moved")))

        // Marking inserted prevents duplicate insertion
        machine.markInserted()
        XCTAssertFalse(machine.canInsert())

        // Marking replaced resets cleanly to idle
        machine.markReplaced()
        XCTAssertEqual(machine.state, .idle)
    }

    func testStaleTranslationInvalidationOnInputEditAndLanguageToggle() {
        var machine = TranslationSessionStateMachine()
        let reqID = UUID()
        _ = machine.beginTranslation(sourceText: "Xin chào", availability: .available(isMock: true), requestID: reqID)
        _ = machine.completeTranslation(
            requestID: reqID,
            translatedText: "你好",
            targetLanguage: .simplifiedChinese,
            isMockResult: true
        )

        // Modifying source text marks prior translation as stale and disables Insert/Replace
        machine.handleInputChanged("Xin chào bạn", isSecureField: false)
        guard case .editing(let updatedSource, let stale) = machine.state else {
            return XCTFail("Expected .editing with stale translation, got \(machine.state)")
        }
        XCTAssertEqual(updatedSource, "Xin chào bạn")
        XCTAssertEqual(stale?.translatedText, "你好")
        XCTAssertFalse(machine.canInsert())
        XCTAssertFalse(machine.canReplace(replacementPlan: .safe(deleteCount: 12)))

        // Re-translate then toggle target language -> also marks stale
        let reqID2 = UUID()
        _ = machine.beginTranslation(sourceText: "Xin chào bạn", availability: .available(isMock: true), requestID: reqID2)
        _ = machine.completeTranslation(
            requestID: reqID2,
            translatedText: "你好朋友",
            targetLanguage: .simplifiedChinese,
            isMockResult: true
        )

        machine.handleTargetLanguageChanged(.traditionalChinese)
        guard case .editing(let langSource, let langStale) = machine.state else {
            return XCTFail("Expected .editing with stale translation after target toggle, got \(machine.state)")
        }
        XCTAssertEqual(langSource, "Xin chào bạn")
        XCTAssertEqual(langStale?.targetLanguage, .simplifiedChinese)
        XCTAssertFalse(machine.canInsert())
    }

    func testEditingWhileTranslatingIgnoresLateResponse() {
        var machine = TranslationSessionStateMachine()
        let reqID = UUID()
        _ = machine.beginTranslation(sourceText: "Xin chào", availability: .available(isMock: true), requestID: reqID)

        // User edits text before the response arrives
        machine.handleInputChanged("Xin chào mọi người", isSecureField: false)
        XCTAssertNil(machine.activeRequestID)

        // Stale async response arrives late -> must be ignored
        let applied = machine.completeTranslation(
            requestID: reqID,
            translatedText: "你好",
            targetLanguage: .simplifiedChinese,
            isMockResult: true
        )
        XCTAssertFalse(applied)
        XCTAssertEqual(machine.state, .editing(sourceText: "Xin chào mọi người", staleTranslation: nil))
    }

    func testTranslationFailurePreservesSourceAndSupportsRetry() {
        var machine = TranslationSessionStateMachine()
        let firstID = UUID()
        _ = machine.beginTranslation(sourceText: "Tập trung đánh boss", availability: .available(isMock: false), requestID: firstID)

        let failed = machine.failTranslation(requestID: firstID, error: .timedOut)
        XCTAssertTrue(failed)
        guard case .translationFailed(let preserved, let message) = machine.state else {
            return XCTFail("Expected translationFailed, got \(machine.state)")
        }
        XCTAssertEqual(preserved, "Tập trung đánh boss")
        XCTAssertFalse(message.isEmpty)
        XCTAssertTrue(machine.state.canRetry)

        let retryID = UUID()
        let retryDecision = machine.retryTranslation(availability: .available(isMock: true), requestID: retryID)
        XCTAssertEqual(
            retryDecision,
            .started(
                requestID: retryID,
                sanitizedText: "Tập trung đánh boss",
                targetLanguage: .simplifiedChinese,
                isMock: true
            )
        )
        XCTAssertEqual(machine.state, .translating(sourceText: "Tập trung đánh boss"))
    }

    func testAvailabilityResolverCoversServiceNotConfiguredFullAccessOfflineAndSecureField() {
        let defaultSettings = TransKeySettings()
        XCTAssertEqual(
            TranslationAvailabilityResolver.resolve(
                settings: defaultSettings,
                hasFullAccess: true,
                isOnline: true,
                isSecureField: false
            ),
            .unavailable(.serviceNotConfigured)
        )

        let configuredSettings = TransKeySettings(backendBaseURL: "https://api.transkey.dev")
        XCTAssertEqual(
            TranslationAvailabilityResolver.resolve(
                settings: configuredSettings,
                hasFullAccess: false,
                isOnline: true,
                isSecureField: false
            ),
            .unavailable(.fullAccessRequired)
        )
        XCTAssertEqual(
            TranslationAvailabilityResolver.resolve(
                settings: configuredSettings,
                hasFullAccess: true,
                isOnline: false,
                isSecureField: false
            ),
            .unavailable(.offline)
        )
        XCTAssertEqual(
            TranslationAvailabilityResolver.resolve(
                settings: configuredSettings,
                hasFullAccess: true,
                isOnline: true,
                isSecureField: true
            ),
            .unavailable(.secureTextEntry)
        )

        let mockSettings = TransKeySettings(useMockTranslation: true)
        XCTAssertEqual(
            TranslationAvailabilityResolver.resolve(
                settings: mockSettings,
                hasFullAccess: false,
                isOnline: false,
                isSecureField: false
            ),
            .available(isMock: true)
        )
        // Even in mock mode, secure fields must disable translation
        XCTAssertEqual(
            TranslationAvailabilityResolver.resolve(
                settings: mockSettings,
                hasFullAccess: true,
                isOnline: true,
                isSecureField: true
            ),
            .unavailable(.secureTextEntry)
        )
    }

    func testResponsiveLayoutMetricsForPortraitAndCompactLandscape() {
        let normalPortrait = TranslationLayoutMetrics.metrics(for: .normal, isCompactHeight: false)
        let normalLandscape = TranslationLayoutMetrics.metrics(for: .normal, isCompactHeight: true)
        let transPortrait = TranslationLayoutMetrics.metrics(for: .translation, isCompactHeight: false)
        let transLandscape = TranslationLayoutMetrics.metrics(for: .translation, isCompactHeight: true)

        XCTAssertFalse(transPortrait.usesSideBySidePanes)
        XCTAssertTrue(transLandscape.usesSideBySidePanes)
        XCTAssertLessThan(normalLandscape.totalEstimatedHeight, normalPortrait.totalEstimatedHeight)
        XCTAssertLessThan(transLandscape.totalEstimatedHeight, transPortrait.totalEstimatedHeight)
        XCTAssertLessThan(transLandscape.keyboardRowsHeight, transPortrait.keyboardRowsHeight)
    }

    func testPresentationHandlesLongMultilineInputAndOutputPlusLoadingAndErrorStates() {
        var machine = TranslationSessionStateMachine(mode: .translation)
        let longVietnamese = [
            "Xin chào mọi người, trận này chúng ta đánh chậm lại một chút.",
            "Đừng vào vội, chờ team đủ đồ rồi tập trung đánh boss ở đường giữa.",
            "Cảm ơn các bạn rất nhiều!",
        ].joined(separator: "\n")
        let longChinese = [
            "大家好，这局我们打稳一点。",
            "别急着上，等队友装备齐了再集中打中路Boss。",
            "非常感谢大家！",
        ].joined(separator: "\n")

        let reqID = UUID()
        _ = machine.beginTranslation(sourceText: longVietnamese, availability: .available(isMock: true), requestID: reqID)

        let loadingPres = TranslationWorkspacePresentation.make(
            machine: machine,
            currentSourceText: longVietnamese,
            replacementPlan: .safe(deleteCount: longVietnamese.count),
            isSecureField: false,
            isMockMode: true
        )
        XCTAssertTrue(loadingPres.isLoading)
        XCTAssertFalse(loadingPres.isTranslateEnabled)
        XCTAssertFalse(loadingPres.isInsertEnabled)
        XCTAssertFalse(loadingPres.isReplaceEnabled)
        XCTAssertEqual(loadingPres.inputText, longVietnamese)

        _ = machine.completeTranslation(
            requestID: reqID,
            translatedText: longChinese,
            targetLanguage: .simplifiedChinese,
            isMockResult: true
        )

        let successPres = TranslationWorkspacePresentation.make(
            machine: machine,
            currentSourceText: longVietnamese,
            replacementPlan: .unsafe(reason: "Cursor moved"),
            isSecureField: false,
            isMockMode: true
        )
        XCTAssertFalse(successPres.isLoading)
        XCTAssertEqual(successPres.resultText, longChinese)
        XCTAssertTrue(successPres.isMockBadgeVisible)
        XCTAssertTrue(successPres.isInsertEnabled)
        XCTAssertFalse(successPres.isReplaceEnabled)
        XCTAssertEqual(successPres.replaceDisabledReason, "Cursor moved")
        XCTAssertEqual(successPres.statusTone, .warning)

        // Error state presentation preserves input and enables Retry
        let failID = UUID()
        _ = machine.beginTranslation(sourceText: longVietnamese, availability: .available(isMock: false), requestID: failID)
        _ = machine.failTranslation(requestID: failID, error: .timedOut)
        let errorPres = TranslationWorkspacePresentation.make(
            machine: machine,
            currentSourceText: longVietnamese,
            replacementPlan: .safe(deleteCount: longVietnamese.count),
            isSecureField: false,
            isMockMode: false
        )
        XCTAssertEqual(errorPres.statusTone, .error)
        XCTAssertEqual(errorPres.inputText, longVietnamese)
        XCTAssertTrue(errorPres.isRetryVisible)
        XCTAssertFalse(errorPres.isInsertEnabled)
        XCTAssertFalse(errorPres.isReplaceEnabled)
    }

    func testMockTranslationClientHandlesMultilineAndForcedErrorFixture() async throws {
        XCTAssertTrue(MockTranslationClient.isDevelopmentMock)

        let mock = MockTranslationClient(simulatedDelayMilliseconds: 0)
        let multiline = try await mock.translate(
            TranslationRequest(text: "Xin chào\nTập trung đánh boss", targetLanguage: .simplifiedChinese)
        )
        XCTAssertEqual(multiline.translatedText, "你好\n集中打Boss")

        let failingMock = MockTranslationClient(simulatedDelayMilliseconds: 0, forcedError: .timedOut)
        do {
            _ = try await failingMock.translate(TranslationRequest(text: "Xin chào"))
            XCTFail("Expected forced timedOut error")
        } catch let error as TranslationClientError {
            XCTAssertEqual(error, .timedOut)
        }
    }

    func testToneChangeInvalidatesTranslationAndCancelPreservesInput() {
        var machine = TranslationSessionStateMachine(
            mode: .translation,
            targetLanguage: .traditionalChinese,
            tone: .gaming
        )

        let reqID = UUID()
        _ = machine.beginTranslation(sourceText: "Đừng đi lẻ", availability: .available(isMock: false), requestID: reqID)

        let loadingPres = TranslationWorkspacePresentation.make(
            machine: machine,
            currentSourceText: "Đừng đi lẻ",
            replacementPlan: .safe(deleteCount: 10),
            isSecureField: false,
            isMockMode: false
        )
        XCTAssertEqual(loadingPres.clearButtonTitle, "Cancel")
        XCTAssertEqual(loadingPres.toneLabel, "Gaming")

        // Cancelling during loading preserves input and drops activeRequestID so late responses are ignored
        machine.cancelActiveTranslation()
        XCTAssertNil(machine.activeRequestID)
        XCTAssertEqual(machine.state, .editing(sourceText: "Đừng đi lẻ", staleTranslation: nil))
        XCTAssertFalse(
            machine.completeTranslation(
                requestID: reqID,
                translatedText: "別單走",
                targetLanguage: .traditionalChinese,
                isMockResult: false
            )
        )

        // Complete a new translation, then change tone -> previous result becomes stale
        let reqID2 = UUID()
        _ = machine.beginTranslation(sourceText: "Đừng đi lẻ", availability: .available(isMock: false), requestID: reqID2)
        XCTAssertTrue(
            machine.completeTranslation(
                requestID: reqID2,
                translatedText: "別單走",
                targetLanguage: .traditionalChinese,
                isMockResult: false
            )
        )

        machine.handleToneChanged(.polite)
        guard case .editing(let preserved, let stale) = machine.state else {
            return XCTFail("Expected stale editing state after tone change, got \(machine.state)")
        }
        XCTAssertEqual(preserved, "Đừng đi lẻ")
        XCTAssertEqual(stale?.translatedText, "別單走")
        XCTAssertFalse(machine.canInsert())
    }

    func testTaiwanGamingPresetAndDeploymentEnvironmentSelection() throws {
        var settings = TransKeySettings()
        XCTAssertFalse(settings.isTaiwanGamingPresetActive)
        XCTAssertEqual(settings.deploymentEnvironment, .production)

        settings.applyTaiwanGamingPreset()
        XCTAssertTrue(settings.isTaiwanGamingPresetActive)
        XCTAssertEqual(settings.targetLanguage, .traditionalChinese)
        XCTAssertEqual(settings.tone, .gaming)

        settings.selectDeploymentEnvironment(.development)
        XCTAssertEqual(settings.deploymentEnvironment, .development)
        XCTAssertEqual(settings.backendBaseURL, AppGroupConfig.defaultDevelopmentBackendURL)
        XCTAssertTrue(settings.isConfiguredBackendEndpoint)
        XCTAssertFalse(settings.isUsingInsecureNonLocalURL)

        // Backward-compatible decoding when older App Group JSON lacks deploymentEnvironment
        let legacyJSON = """
        {
          "targetLanguage": "zh-TW",
          "tone": "gaming",
          "telexEnabled": true,
          "autoCapitalize": true,
          "backendBaseURL": "https://api.transkey.dev",
          "useMockTranslation": false,
          "hasCompletedOnboarding": true
        }
        """.data(using: .utf8)!
        let decoded = try JSONDecoder().decode(TransKeySettings.self, from: legacyJSON)
        XCTAssertEqual(decoded.targetLanguage, .traditionalChinese)
        XCTAssertEqual(decoded.tone, .gaming)
        XCTAssertEqual(decoded.deploymentEnvironment, .production)
    }
}
