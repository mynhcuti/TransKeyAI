import Foundation

/// Result of evaluating whether translation can run right now.
public enum TranslationAvailability: Equatable, Sendable {
    case available(isMock: Bool)
    case unavailable(TranslationUnavailableReason)
}

/// Resolves whether translation can execute given user settings, iOS Full Access, network, and field privacy.
public enum TranslationAvailabilityResolver {
    public static func resolve(
        settings: TransKeySettings,
        hasFullAccess: Bool,
        isOnline: Bool,
        isSecureField: Bool
    ) -> TranslationAvailability {
        if isSecureField {
            return .unavailable(.secureTextEntry)
        }
        if settings.useMockTranslation {
            return .available(isMock: true)
        }
        if !settings.isConfiguredBackendEndpoint {
            return .unavailable(.serviceNotConfigured)
        }
        if !hasFullAccess {
            return .unavailable(.fullAccessRequired)
        }
        if !isOnline {
            return .unavailable(.offline)
        }
        return .available(isMock: false)
    }
}

/// Decision returned when the user explicitly taps Translate or Retry.
public enum TranslationRequestStart: Equatable, Sendable {
    case started(requestID: UUID, sanitizedText: String, targetLanguage: TargetLanguage, isMock: Bool)
    case ignoredAlreadyTranslating
    case ignoredEmptyInput
    case unavailable(TranslationUnavailableReason)
}

/// Pure, Foundation-only state machine governing keyboard mode switching (Normal <-> Translation),
/// explicit translation lifecycle transitions, duplicate-request guards, stale translation invalidation,
/// and Insert/Replace action preconditions.
public struct TranslationSessionStateMachine: Equatable, Sendable {
    public private(set) var mode: KeyboardMode
    public private(set) var state: TranslationState
    public private(set) var targetLanguage: TargetLanguage
    public private(set) var tone: TranslationTone
    public private(set) var activeRequestID: UUID?

    public init(
        mode: KeyboardMode = .normal,
        state: TranslationState = .idle,
        targetLanguage: TargetLanguage = .simplifiedChinese,
        tone: TranslationTone = .natural
    ) {
        self.mode = mode
        self.state = state
        self.targetLanguage = targetLanguage
        self.tone = tone
        self.activeRequestID = nil
    }

    // MARK: - Mode Switching

    public mutating func setMode(
        _ newMode: KeyboardMode,
        currentSourceText: String,
        isSecureField: Bool
    ) {
        mode = newMode
        if newMode == .translation {
            syncInputForTranslationMode(currentSourceText, isSecureField: isSecureField)
        }
    }

    public mutating func toggleMode(currentSourceText: String, isSecureField: Bool) {
        let nextMode: KeyboardMode = (mode == .normal) ? .translation : .normal
        setMode(nextMode, currentSourceText: currentSourceText, isSecureField: isSecureField)
    }

    // MARK: - Input & Preferences Changes

    /// Updates state when the user edits Vietnamese input (or host context changes).
    /// Marks any prior completed translation as stale so outdated Chinese text is never inserted silently.
    public mutating func handleInputChanged(_ rawText: String, isSecureField: Bool) {
        if isSecureField {
            activeRequestID = nil
            state = (mode == .translation) ? .unavailable(sourceText: nil, reason: .secureTextEntry) : .idle
            return
        }

        let trimmed = rawText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            activeRequestID = nil
            state = .idle
            return
        }

        switch state {
        case .idle:
            state = .editing(sourceText: rawText, staleTranslation: nil)

        case .editing(_, let existingStale):
            state = .editing(sourceText: rawText, staleTranslation: existingStale)

        case .translating(let previousSource):
            if rawText != previousSource {
                // Invalidate in-flight request so its stale response will be ignored when it returns.
                activeRequestID = nil
                state = .editing(sourceText: rawText, staleTranslation: nil)
            }

        case .translated(let snapshot):
            if trimmed != snapshot.sourceText.trimmingCharacters(in: .whitespacesAndNewlines) {
                let stale = StaleTranslation(
                    originalSourceText: snapshot.sourceText,
                    translatedText: snapshot.translatedText,
                    targetLanguage: snapshot.targetLanguage,
                    isMockResult: snapshot.isMockResult
                )
                state = .editing(sourceText: rawText, staleTranslation: stale)
            }

        case .translationFailed(let previousSource, _):
            if rawText != previousSource {
                state = .editing(sourceText: rawText, staleTranslation: nil)
            }

        case .unavailable(let previousSource, _):
            if rawText != previousSource {
                state = .editing(sourceText: rawText, staleTranslation: nil)
            }
        }
    }

    /// Updates target Chinese variant and marks any existing translation for the other variant as stale.
    public mutating func handleTargetLanguageChanged(_ newLanguage: TargetLanguage) {
        guard targetLanguage != newLanguage else { return }
        cancelActiveTranslation()
        targetLanguage = newLanguage

        if case .translated(let snapshot) = state, snapshot.targetLanguage != newLanguage {
            let stale = StaleTranslation(
                originalSourceText: snapshot.sourceText,
                translatedText: snapshot.translatedText,
                targetLanguage: snapshot.targetLanguage,
                isMockResult: snapshot.isMockResult
            )
            state = .editing(sourceText: snapshot.sourceText, staleTranslation: stale)
        }
    }

    /// Updates active translation tone and marks any existing translation as stale so the user can re-translate in the new tone.
    public mutating func handleToneChanged(_ newTone: TranslationTone) {
        guard tone != newTone else { return }
        cancelActiveTranslation()
        tone = newTone

        if case .translated(let snapshot) = state {
            let stale = StaleTranslation(
                originalSourceText: snapshot.sourceText,
                translatedText: snapshot.translatedText,
                targetLanguage: snapshot.targetLanguage,
                isMockResult: snapshot.isMockResult
            )
            state = .editing(sourceText: snapshot.sourceText, staleTranslation: stale)
        }
    }

    // MARK: - Explicit Translation Lifecycle

    /// Begins a user-initiated translation request. Prevents duplicate concurrent requests and empty submissions.
    public mutating func beginTranslation(
        sourceText: String,
        availability: TranslationAvailability,
        requestID: UUID = UUID()
    ) -> TranslationRequestStart {
        if case .translating = state {
            return .ignoredAlreadyTranslating
        }

        let sanitized = sourceText.trimmingCharacters(in: .whitespacesAndNewlines)

        switch availability {
        case .unavailable(let reason):
            activeRequestID = nil
            mode = .translation
            let preserved: String? = (reason == .secureTextEntry || sanitized.isEmpty) ? nil : sanitized
            state = .unavailable(sourceText: preserved, reason: reason)
            return .unavailable(reason)

        case .available(let isMock):
            guard !sanitized.isEmpty else {
                return .ignoredEmptyInput
            }
            activeRequestID = requestID
            mode = .translation
            state = .translating(sourceText: sanitized)
            return .started(
                requestID: requestID,
                sanitizedText: sanitized,
                targetLanguage: targetLanguage,
                isMock: isMock
            )
        }
    }

    /// Applies a completed translation response if its requestID still matches the active request.
    @discardableResult
    public mutating func completeTranslation(
        requestID: UUID,
        translatedText: String,
        targetLanguage: TargetLanguage,
        isMockResult: Bool
    ) -> Bool {
        guard activeRequestID == requestID,
              case .translating(let sourceText) = state else {
            return false
        }

        activeRequestID = nil
        let cleaned = translatedText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else {
            state = .translationFailed(
                sourceText: sourceText,
                message: TranslationClientError.invalidResponse.localizedDescription
            )
            return true
        }

        state = .translated(
            TranslationResultSnapshot(
                sourceText: sourceText,
                translatedText: cleaned,
                targetLanguage: targetLanguage,
                isMockResult: isMockResult,
                didInsert: false
            )
        )
        return true
    }

    /// Applies a failed translation outcome if its requestID still matches the active request.
    @discardableResult
    public mutating func failTranslation(
        requestID: UUID,
        error: TranslationClientError
    ) -> Bool {
        guard activeRequestID == requestID,
              case .translating(let sourceText) = state else {
            return false
        }

        activeRequestID = nil
        switch error {
        case .cancelled:
            state = .editing(sourceText: sourceText, staleTranslation: nil)
        case .offline:
            state = .unavailable(sourceText: sourceText, reason: .offline)
        case .emptyInput:
            state = .idle
        default:
            state = .translationFailed(sourceText: sourceText, message: error.localizedDescription)
        }
        return true
    }

    /// Retries translation using the preserved source text when in a failed, unavailable, or translated state.
    public mutating func retryTranslation(
        availability: TranslationAvailability,
        requestID: UUID = UUID()
    ) -> TranslationRequestStart {
        guard state.canRetry, let sourceText = state.preservedOriginalText else {
            return .ignoredEmptyInput
        }
        return beginTranslation(sourceText: sourceText, availability: availability, requestID: requestID)
    }

    public mutating func cancelActiveTranslation() {
        guard activeRequestID != nil || state.isTranslating else { return }
        activeRequestID = nil
        if case .translating(let sourceText) = state {
            let trimmed = sourceText.trimmingCharacters(in: .whitespacesAndNewlines)
            state = trimmed.isEmpty ? .idle : .editing(sourceText: sourceText, staleTranslation: nil)
        }
    }

    // MARK: - Result Actions

    /// Records that the current translated text has been inserted so repeated taps do not duplicate it.
    public mutating func markInserted() {
        if case .translated(let snapshot) = state {
            state = .translated(snapshot.markingInserted())
        }
    }

    /// Resets state after a verified Replace commits the translation into the host field.
    public mutating func markReplaced() {
        activeRequestID = nil
        state = .idle
    }

    /// Clears workspace input/result and cancels any in-flight request.
    public mutating func clear() {
        activeRequestID = nil
        state = .idle
    }

    // MARK: - Action Preconditions

    public func canTranslate(currentSourceText: String, isSecureField: Bool) -> Bool {
        guard !isSecureField, !state.isTranslating else { return false }
        let trimmed = currentSourceText.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            return true
        }
        if let preserved = state.preservedOriginalText {
            return !preserved.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
        return false
    }

    public func canInsert() -> Bool {
        guard case .translated(let snapshot) = state else { return false }
        return !snapshot.didInsert && !snapshot.translatedText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    public func canReplace(replacementPlan: ReplacementPlan) -> Bool {
        guard case .translated(let snapshot) = state,
              !snapshot.translatedText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return false
        }
        if case .safe = replacementPlan {
            return true
        }
        return false
    }

    public func canClear(currentSourceText: String) -> Bool {
        if !currentSourceText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return true
        }
        return state != .idle
    }

    // MARK: - Helpers

    private mutating func syncInputForTranslationMode(_ currentSourceText: String, isSecureField: Bool) {
        if isSecureField {
            activeRequestID = nil
            state = .unavailable(sourceText: nil, reason: .secureTextEntry)
            return
        }

        let trimmed = currentSourceText.trimmingCharacters(in: .whitespacesAndNewlines)
        switch state {
        case .idle:
            if !trimmed.isEmpty {
                state = .editing(sourceText: currentSourceText, staleTranslation: nil)
            }
        case .editing(_, let stale):
            state = trimmed.isEmpty ? .idle : .editing(sourceText: currentSourceText, staleTranslation: stale)
        case .unavailable(_, .secureTextEntry):
            state = trimmed.isEmpty ? .idle : .editing(sourceText: currentSourceText, staleTranslation: nil)
        case .translating, .translated, .translationFailed, .unavailable:
            break
        }
    }
}

/// Pure-Foundation layout dimensions for portrait and compact/landscape keyboard heights.
public struct TranslationLayoutMetrics: Equatable, Sendable {
    public let isCompactHeight: Bool
    public let usesSideBySidePanes: Bool
    public let headerHeight: Double
    public let inputPaneHeight: Double
    public let resultPaneHeight: Double
    public let actionBarHeight: Double
    public let keyboardRowsHeight: Double

    public static func metrics(
        for mode: KeyboardMode,
        isCompactHeight: Bool,
        sizePreset: KeyboardSizePreset = .standard
    ) -> TranslationLayoutMetrics {
        let delta = sizePreset.rowHeightDelta
        switch (mode, isCompactHeight) {
        case (.normal, false):
            return TranslationLayoutMetrics(
                isCompactHeight: false,
                usesSideBySidePanes: false,
                headerHeight: 44,
                inputPaneHeight: 0,
                resultPaneHeight: 0,
                actionBarHeight: 0,
                keyboardRowsHeight: max(180, 216 + delta)
            )
        case (.normal, true):
            return TranslationLayoutMetrics(
                isCompactHeight: true,
                usesSideBySidePanes: false,
                headerHeight: 36,
                inputPaneHeight: 0,
                resultPaneHeight: 0,
                actionBarHeight: 0,
                keyboardRowsHeight: max(136, 162 + delta)
            )
        case (.translation, false):
            return TranslationLayoutMetrics(
                isCompactHeight: false,
                usesSideBySidePanes: false,
                headerHeight: 34,
                inputPaneHeight: 44,
                resultPaneHeight: 54,
                actionBarHeight: 34,
                keyboardRowsHeight: max(168, 192 + delta)
            )
        case (.translation, true):
            return TranslationLayoutMetrics(
                isCompactHeight: true,
                usesSideBySidePanes: true,
                headerHeight: 30,
                inputPaneHeight: 50,
                resultPaneHeight: 50,
                actionBarHeight: 30,
                keyboardRowsHeight: max(130, 146 + delta)
            )
        }
    }

    public var totalEstimatedHeight: Double {
        if inputPaneHeight == 0 {
            return headerHeight + keyboardRowsHeight
        }
        let contentHeight = usesSideBySidePanes
            ? max(inputPaneHeight, resultPaneHeight)
            : (inputPaneHeight + resultPaneHeight)
        return headerHeight + contentHeight + actionBarHeight + keyboardRowsHeight + 18
    }
}

/// Presentation snapshot consumed by the UIKit translation workspace view,
/// keeping formatting, badge copy, and button enablement rules 100% testable in `TransKeyCoreTests`.
public struct TranslationWorkspacePresentation: Equatable, Sendable {
    public let directionLabel: String
    public let toneLabel: String
    public let isMockBadgeVisible: Bool
    public let inputText: String
    public let inputPlaceholder: String
    public let resultText: String
    public let resultPlaceholder: String
    public let isResultDimmed: Bool
    public let statusBannerIcon: String?
    public let statusBannerText: String?
    public let statusTone: StatusTone
    public let isLoading: Bool
    public let isTranslateEnabled: Bool
    public let isInsertEnabled: Bool
    public let insertButtonTitle: String
    public let isReplaceEnabled: Bool
    public let replaceDisabledReason: String?
    public let isRetryVisible: Bool
    public let isClearEnabled: Bool
    public let clearButtonTitle: String

    public enum StatusTone: Equatable, Sendable {
        case none
        case info
        case warning
        case error
    }

    public static func make(
        machine: TranslationSessionStateMachine,
        currentSourceText: String,
        replacementPlan: ReplacementPlan,
        isSecureField: Bool,
        isMockMode: Bool
    ) -> TranslationWorkspacePresentation {
        let directionLabel = "VI → \(machine.targetLanguage.shortCode)"
        let toneLabel = machine.tone == .gaming ? "Gaming" : machine.tone.displayName
        let displayedInput = currentSourceText.isEmpty ? (machine.state.preservedOriginalText ?? "") : currentSourceText
        let canTranslate = machine.canTranslate(currentSourceText: displayedInput, isSecureField: isSecureField)
        let canInsert = machine.canInsert()
        let canReplace = machine.canReplace(replacementPlan: replacementPlan)
        let canClear = machine.canClear(currentSourceText: displayedInput)
        let clearTitle = machine.state.isTranslating ? "Cancel" : "Clear"

        var replaceDisabledReason: String?
        if case .translated = machine.state, !canReplace, case .unsafe(let reason) = replacementPlan {
            replaceDisabledReason = reason
        }

        let insertTitle: String
        if case .translated(let snapshot) = machine.state, snapshot.didInsert {
            insertTitle = "Inserted"
        } else {
            insertTitle = "Insert"
        }

        switch machine.state {
        case .idle:
            return TranslationWorkspacePresentation(
                directionLabel: directionLabel,
                toneLabel: toneLabel,
                isMockBadgeVisible: isMockMode,
                inputText: "",
                inputPlaceholder: "Type Vietnamese below, then tap Translate…",
                resultText: "",
                resultPlaceholder: "Chinese translation appears here after you tap Translate.",
                isResultDimmed: false,
                statusBannerIcon: nil,
                statusBannerText: nil,
                statusTone: .none,
                isLoading: false,
                isTranslateEnabled: canTranslate,
                isInsertEnabled: false,
                insertButtonTitle: insertTitle,
                isReplaceEnabled: false,
                replaceDisabledReason: nil,
                isRetryVisible: false,
                isClearEnabled: canClear,
                clearButtonTitle: clearTitle
            )

        case .editing(let sourceText, let stale):
            let hasStale = stale != nil
            return TranslationWorkspacePresentation(
                directionLabel: directionLabel,
                toneLabel: toneLabel,
                isMockBadgeVisible: isMockMode || (stale?.isMockResult == true),
                inputText: displayedInput.isEmpty ? sourceText : displayedInput,
                inputPlaceholder: "Type Vietnamese below, then tap Translate…",
                resultText: stale?.translatedText ?? "",
                resultPlaceholder: "Tap Translate to translate to \(machine.targetLanguage.shortCode).",
                isResultDimmed: hasStale,
                statusBannerIcon: hasStale ? "clock.arrow.circlepath" : nil,
                statusBannerText: hasStale ? "Input or settings changed — tap Translate to update." : nil,
                statusTone: hasStale ? .warning : .none,
                isLoading: false,
                isTranslateEnabled: canTranslate,
                isInsertEnabled: false,
                insertButtonTitle: insertTitle,
                isReplaceEnabled: false,
                replaceDisabledReason: nil,
                isRetryVisible: false,
                isClearEnabled: canClear,
                clearButtonTitle: clearTitle
            )

        case .translating(let sourceText):
            return TranslationWorkspacePresentation(
                directionLabel: directionLabel,
                toneLabel: toneLabel,
                isMockBadgeVisible: isMockMode,
                inputText: sourceText,
                inputPlaceholder: "Type Vietnamese below…",
                resultText: "",
                resultPlaceholder: "Translating Vietnamese to \(machine.targetLanguage.shortCode)…",
                isResultDimmed: false,
                statusBannerIcon: nil,
                statusBannerText: "Translating Vietnamese to \(machine.targetLanguage.shortCode)…",
                statusTone: .info,
                isLoading: true,
                isTranslateEnabled: false,
                isInsertEnabled: false,
                insertButtonTitle: insertTitle,
                isReplaceEnabled: false,
                replaceDisabledReason: nil,
                isRetryVisible: false,
                isClearEnabled: true,
                clearButtonTitle: clearTitle
            )

        case .translated(let snapshot):
            let bannerIcon: String?
            let bannerText: String?
            let bannerTone: StatusTone
            if let reason = replaceDisabledReason {
                bannerIcon = "info.circle.fill"
                bannerText = reason
                bannerTone = .warning
            } else if snapshot.isMockResult {
                bannerIcon = "wrench.and.screwdriver"
                bannerText = "Mock preview translation (development/demo fixture — not a live AI backend)."
                bannerTone = .info
            } else {
                bannerIcon = nil
                bannerText = nil
                bannerTone = .none
            }

            return TranslationWorkspacePresentation(
                directionLabel: directionLabel,
                toneLabel: toneLabel,
                isMockBadgeVisible: snapshot.isMockResult || isMockMode,
                inputText: snapshot.sourceText,
                inputPlaceholder: "Type Vietnamese below…",
                resultText: snapshot.translatedText,
                resultPlaceholder: "",
                isResultDimmed: false,
                statusBannerIcon: bannerIcon,
                statusBannerText: bannerText,
                statusTone: bannerTone,
                isLoading: false,
                isTranslateEnabled: canTranslate,
                isInsertEnabled: canInsert,
                insertButtonTitle: insertTitle,
                isReplaceEnabled: canReplace,
                replaceDisabledReason: replaceDisabledReason,
                isRetryVisible: true,
                isClearEnabled: true,
                clearButtonTitle: clearTitle
            )

        case .translationFailed(let sourceText, let message):
            return TranslationWorkspacePresentation(
                directionLabel: directionLabel,
                toneLabel: toneLabel,
                isMockBadgeVisible: isMockMode,
                inputText: sourceText,
                inputPlaceholder: "Type Vietnamese below…",
                resultText: "",
                resultPlaceholder: "Translation failed. Your Vietnamese text is preserved.",
                isResultDimmed: false,
                statusBannerIcon: "exclamationmark.triangle.fill",
                statusBannerText: message,
                statusTone: .error,
                isLoading: false,
                isTranslateEnabled: canTranslate,
                isInsertEnabled: false,
                insertButtonTitle: insertTitle,
                isReplaceEnabled: false,
                replaceDisabledReason: nil,
                isRetryVisible: machine.state.canRetry,
                isClearEnabled: true,
                clearButtonTitle: clearTitle
            )

        case .unavailable(let sourceText, let reason):
            return TranslationWorkspacePresentation(
                directionLabel: directionLabel,
                toneLabel: toneLabel,
                isMockBadgeVisible: isMockMode,
                inputText: sourceText ?? "",
                inputPlaceholder: reason == .secureTextEntry
                    ? "Password field — input hidden"
                    : "Type Vietnamese below…",
                resultText: "",
                resultPlaceholder: "Offline Vietnamese typing remains active below.",
                isResultDimmed: false,
                statusBannerIcon: reason.iconName,
                statusBannerText: reason.userMessage,
                statusTone: .warning,
                isLoading: false,
                isTranslateEnabled: canTranslate && reason != .secureTextEntry,
                isInsertEnabled: false,
                insertButtonTitle: insertTitle,
                isReplaceEnabled: false,
                replaceDisabledReason: nil,
                isRetryVisible: machine.state.canRetry,
                isClearEnabled: canClear,
                clearButtonTitle: clearTitle
            )
        }
    }
}
