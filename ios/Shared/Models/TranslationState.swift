import Foundation

/// Active visual mode of the TransKey AI custom keyboard.
public enum KeyboardMode: Equatable, Sendable {
    /// Standard Vietnamese QWERTY keyboard with compact top toolbar.
    case normal
    /// Dedicated translation workspace integrated above the keyboard rows.
    case translation
}

/// Specific reason why translation is currently unavailable while offline Vietnamese typing stays active.
public enum TranslationUnavailableReason: Equatable, Sendable {
    case serviceNotConfigured
    case fullAccessRequired
    case offline
    case secureTextEntry

    public var iconName: String {
        switch self {
        case .serviceNotConfigured:
            return "bolt.horizontal.circle"
        case .fullAccessRequired:
            return "lock.shield"
        case .offline:
            return "wifi.slash"
        case .secureTextEntry:
            return "lock.fill"
        }
    }

    public var userMessage: String {
        switch self {
        case .serviceNotConfigured:
            return "Translation service is not connected yet. Enable Offline Demo Mode in TransKey AI Settings to preview translation UI, or keep typing Vietnamese offline."
        case .fullAccessRequired:
            return "Allow Full Access in Settings → Keyboards → TransKey AI to use online translation. Offline Vietnamese typing still works."
        case .offline:
            return "No internet connection. Your Vietnamese text is preserved — retry when online."
        case .secureTextEntry:
            return "Translation is disabled in password and secure fields for your privacy."
        }
    }

    public var allowsRetry: Bool {
        switch self {
        case .offline, .fullAccessRequired, .serviceNotConfigured:
            return true
        case .secureTextEntry:
            return false
        }
    }
}

/// Previous translation preserved in dimmed/outdated form when the user edits the Vietnamese input
/// or changes the target Chinese variant.
public struct StaleTranslation: Equatable, Sendable {
    public let originalSourceText: String
    public let translatedText: String
    public let targetLanguage: TargetLanguage
    public let isMockResult: Bool

    public init(
        originalSourceText: String,
        translatedText: String,
        targetLanguage: TargetLanguage,
        isMockResult: Bool
    ) {
        self.originalSourceText = originalSourceText
        self.translatedText = translatedText
        self.targetLanguage = targetLanguage
        self.isMockResult = isMockResult
    }
}

/// Completed translation result held in memory only for the active keyboard turn (never persisted).
public struct TranslationResultSnapshot: Equatable, Sendable {
    public let sourceText: String
    public let translatedText: String
    public let targetLanguage: TargetLanguage
    public let isMockResult: Bool
    public let didInsert: Bool

    public init(
        sourceText: String,
        translatedText: String,
        targetLanguage: TargetLanguage,
        isMockResult: Bool,
        didInsert: Bool = false
    ) {
        self.sourceText = sourceText
        self.translatedText = translatedText
        self.targetLanguage = targetLanguage
        self.isMockResult = isMockResult
        self.didInsert = didInsert
    }

    public func markingInserted() -> TranslationResultSnapshot {
        TranslationResultSnapshot(
            sourceText: sourceText,
            translatedText: translatedText,
            targetLanguage: targetLanguage,
            isMockResult: isMockResult,
            didInsert: true
        )
    }
}

/// Explicit UI state machine states for the in-keyboard translation workflow.
public enum TranslationState: Equatable, Sendable {
    case idle
    case editing(sourceText: String, staleTranslation: StaleTranslation?)
    case translating(sourceText: String)
    case translated(TranslationResultSnapshot)
    case translationFailed(sourceText: String, message: String)
    case unavailable(sourceText: String?, reason: TranslationUnavailableReason)

    public var isPanelVisible: Bool {
        switch self {
        case .idle:
            return false
        case .editing, .translating, .translated, .translationFailed, .unavailable:
            return true
        }
    }

    public var isTranslating: Bool {
        if case .translating = self {
            return true
        }
        return false
    }

    public var preservedOriginalText: String? {
        switch self {
        case .idle:
            return nil
        case .editing(let sourceText, _),
             .translating(let sourceText),
             .translationFailed(let sourceText, _):
            return sourceText
        case .translated(let snapshot):
            return snapshot.sourceText
        case .unavailable(let sourceText, _):
            return sourceText
        }
    }

    public var translatedText: String? {
        if case .translated(let snapshot) = self {
            return snapshot.translatedText
        }
        return nil
    }

    public var staleTranslation: StaleTranslation? {
        if case .editing(_, let stale) = self {
            return stale
        }
        return nil
    }

    public var canRetry: Bool {
        switch self {
        case .translationFailed(let sourceText, _):
            return !sourceText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        case .unavailable(let sourceText, let reason):
            guard reason.allowsRetry, let sourceText else { return false }
            return !sourceText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        case .translated(let snapshot):
            return !snapshot.sourceText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        case .idle, .editing, .translating:
            return false
        }
    }
}
