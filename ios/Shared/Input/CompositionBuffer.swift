import Foundation

/// Describes the exact edit to apply to UITextDocumentProxy for a single keystroke.
public struct TextDelta: Equatable, Sendable {
    public let deleteBackwardCount: Int
    public let insertText: String

    public init(deleteBackwardCount: Int = 0, insertText: String = "") {
        self.deleteBackwardCount = deleteBackwardCount
        self.insertText = insertText
    }
}

/// Result of checking whether the tracked Vietnamese text can be safely replaced in the host field.
public enum ReplacementPlan: Equatable, Sendable {
    case safe(deleteCount: Int)
    case unsafe(reason: String)
}

/// Tracks user-authored text entered through TransKey AI during the active turn.
/// Designed around UITextDocumentProxy limitations: never assumes complete access
/// to arbitrary host text history, and never blindly deletes unsynchronized text.
public struct CompositionBuffer: Sendable {
    public private(set) var fullText: String = ""
    public private(set) var activeWord: String = ""
    public private(set) var isSynchronized: Bool = true
    public private(set) var isSecureEntrySuspended: Bool = false

    private let telexEngine: VietnameseTelexEngine

    public init(telexEngine: VietnameseTelexEngine = VietnameseTelexEngine()) {
        self.telexEngine = telexEngine
    }

    public var trimmedText: String {
        fullText.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    public var isEmpty: Bool {
        trimmedText.isEmpty
    }

    public mutating func setSecureEntry(_ isSecure: Bool) {
        isSecureEntrySuspended = isSecure
        if isSecure {
            clear()
        }
    }

    /// Processes a typed character or string and returns the delta to apply to the host proxy.
    public mutating func insertText(_ text: String, telexEnabled: Bool) -> TextDelta {
        if isSecureEntrySuspended {
            return TextDelta(deleteBackwardCount: 0, insertText: text)
        }

        // Single letter with Telex enabled transforms activeWord in-place.
        if telexEnabled, text.count == 1, let char = text.first, char.isLetter {
            let previousWord = activeWord
            let updatedWord = telexEngine.process(word: previousWord, input: char)

            let commonPrefixCount = sharedPrefixLength(previousWord, updatedWord)
            let deleteCount = previousWord.count - commonPrefixCount
            let suffixToInsert = String(updatedWord.dropFirst(commonPrefixCount))

            if deleteCount > 0 {
                fullText.removeLast(min(deleteCount, fullText.count))
            }
            fullText.append(suffixToInsert)
            activeWord = updatedWord

            return TextDelta(deleteBackwardCount: deleteCount, insertText: suffixToInsert)
        }

        // Any whitespace, punctuation, digit, or non-Telex multi-character input ends the active word.
        if text.contains(where: { !$0.isLetter }) || !telexEnabled {
            if text.allSatisfy({ $0.isLetter }) {
                activeWord.append(text)
            } else {
                activeWord = ""
            }
        }
        fullText.append(text)
        return TextDelta(deleteBackwardCount: 0, insertText: text)
    }

    public mutating func insertSpace() -> TextDelta {
        if isSecureEntrySuspended {
            return TextDelta(deleteBackwardCount: 0, insertText: " ")
        }
        activeWord = ""
        fullText.append(" ")
        return TextDelta(deleteBackwardCount: 0, insertText: " ")
    }

    public mutating func insertNewline() -> TextDelta {
        clear()
        return TextDelta(deleteBackwardCount: 0, insertText: "\n")
    }

    public mutating func deleteBackward() -> TextDelta {
        if isSecureEntrySuspended {
            return TextDelta(deleteBackwardCount: 1, insertText: "")
        }

        if !fullText.isEmpty {
            fullText.removeLast()
        }
        if !activeWord.isEmpty {
            activeWord.removeLast()
        } else {
            activeWord = trailingWord(in: fullText)
        }
        return TextDelta(deleteBackwardCount: 1, insertText: "")
    }

    /// Reconciles buffer state when the host application reports a text/selection change.
    public mutating func reconcile(documentContextBeforeInput: String?) {
        guard !isSecureEntrySuspended, !fullText.isEmpty else { return }

        guard let context = documentContextBeforeInput else {
            // Some host apps (such as custom game engines) return nil context even when typing normally.
            // Keep existing buffer state without falsely invalidating it.
            return
        }

        if context.isEmpty {
            // Host field was cleared (e.g., user hit Send in chat).
            clear()
            return
        }

        // Check whether the host's trailing context still matches what we tracked.
        let compareLength = min(context.count, fullText.count)
        let contextTail = String(context.suffix(compareLength))
        let bufferTail = String(fullText.suffix(compareLength))

        if contextTail == bufferTail {
            isSynchronized = true
        } else {
            // Cursor moved or host modified the field externally.
            isSynchronized = false
            activeWord = ""
        }
    }

    /// Evaluates whether the tracked original text can be safely deleted and replaced.
    public func replacementPlan(documentContextBeforeInput: String?) -> ReplacementPlan {
        guard !fullText.isEmpty else {
            return .unsafe(reason: "No tracked original text to replace. Use Insert instead.")
        }

        if let context = documentContextBeforeInput {
            if context.hasSuffix(fullText) {
                return .safe(deleteCount: fullText.count)
            }
            // If host provides a shorter window than fullText, verify full suffix match on the window
            // only if we never lost synchronization.
            if isSynchronized, !context.isEmpty, fullText.hasSuffix(context) {
                return .safe(deleteCount: fullText.count)
            }
            return .unsafe(
                reason: "The cursor moved or the app changed the text field. Use Insert to avoid deleting unintended text."
            )
        }

        // Host does not expose document context (common in some game engines).
        if isSynchronized {
            return .safe(deleteCount: fullText.count)
        }
        return .unsafe(
            reason: "This app restricts text access. Use Insert so your existing text is not accidentally removed."
        )
    }

    /// Marks the tracked composition as no longer verified against the host field
    /// (for example, when host context disappears or cursor position can no longer be confirmed).
    public mutating func invalidateSynchronization() {
        isSynchronized = false
        activeWord = ""
    }

    /// Called after translated text is inserted or replaced so it will not be re-translated.
    public mutating func markCommitted() {
        clear()
    }

    public mutating func clear() {
        fullText = ""
        activeWord = ""
        isSynchronized = true
    }

    /// Resolves the best available source text to translate:
    /// prefers our tracked composition buffer; falls back cautiously to the last line of
    /// `documentContextBeforeInput` if the buffer is empty (e.g., user switched into TransKey after typing).
    public func resolveTextForTranslation(documentContextBeforeInput: String?) -> String {
        let tracked = trimmedText
        if !tracked.isEmpty {
            return tracked
        }
        guard let context = documentContextBeforeInput else {
            return ""
        }
        let lastLine = context.split(separator: "\n", omittingEmptySubsequences: false).last.map(String.init) ?? context
        return lastLine.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    // MARK: - Helpers

    private func sharedPrefixLength(_ lhs: String, _ rhs: String) -> Int {
        var count = 0
        for (a, b) in zip(lhs, rhs) {
            if a == b {
                count += 1
            } else {
                break
            }
        }
        return count
    }

    private func trailingWord(in text: String) -> String {
        var reversed: [Character] = []
        for ch in text.reversed() {
            if ch.isLetter {
                reversed.append(ch)
            } else {
                break
            }
        }
        return String(reversed.reversed())
    }
}
