import Foundation

/// Foundation-only abstraction over `UITextDocumentProxy` so insertion, deletion,
/// safe replacement, and host reconciliation logic can be thoroughly unit-tested without UIKit.
public protocol TextDocumentEditingProxy: AnyObject {
    var documentContextBeforeInput: String? { get }
    var documentContextAfterInput: String? { get }
    var isSecureTextEntryEnabled: Bool { get }
    func insertText(_ text: String)
    func deleteBackward()
}

/// Outcome of inserting a translated Chinese result at the host cursor.
public enum InsertActionOutcome: Equatable, Sendable {
    case inserted(text: String)
    case skippedEmpty
}

/// Outcome of replacing the active Vietnamese composition with a translated Chinese result.
public enum ReplaceActionOutcome: Equatable, Sendable {
    case replaced(deletedCount: Int, insertedText: String)
    case cannotReplace(reason: String)
}

/// Coordinates `CompositionBuffer` with any `TextDocumentEditingProxy` safely.
/// Enforces conservative Insert and Replace guarantees around iOS `UITextDocumentProxy` limitations:
/// - Never assumes access to the entire host document.
/// - Never deletes arbitrary surrounding text or uses guessed cursor offsets.
/// - Disables Replace when host context is unavailable, changed externally, or cursor moved.
public final class TextDocumentSession {
    public private(set) var buffer: CompositionBuffer
    private let requireVerifiedContextForReplace: Bool
    private var hasObservedHostContext: Bool = false

    public init(
        buffer: CompositionBuffer = CompositionBuffer(),
        requireVerifiedContextForReplace: Bool = true
    ) {
        self.buffer = buffer
        self.requireVerifiedContextForReplace = requireVerifiedContextForReplace
    }

    public var currentBufferText: String {
        buffer.trimmedText
    }

    public var rawBufferText: String {
        buffer.fullText
    }

    public func updateSecureEntryStatus(proxy: TextDocumentEditingProxy) {
        buffer.setSecureEntry(proxy.isSecureTextEntryEnabled)
    }

    public func handleTextDidChange(proxy: TextDocumentEditingProxy) {
        updateSecureEntryStatus(proxy: proxy)
        guard !proxy.isSecureTextEntryEnabled else { return }

        if let before = proxy.documentContextBeforeInput {
            hasObservedHostContext = true
            buffer.reconcile(documentContextBeforeInput: before)
        } else if hasObservedHostContext {
            hasObservedHostContext = false
            // Host previously exposed context, then stopped exposing it;
            // we can no longer guarantee the cursor is still at the end of our composition.
            buffer.invalidateSynchronization()
        } else {
            buffer.reconcile(documentContextBeforeInput: nil)
        }
    }

    /// Recheck the host before applying a Telex delta that may include deletions.
    public func insertCharacter(_ text: String, telexEnabled: Bool, proxy: TextDocumentEditingProxy) {
        handleTextDidChange(proxy: proxy)
        let delta = buffer.insertText(text, telexEnabled: telexEnabled)
        apply(delta: delta, to: proxy)
    }

    public func insertSpace(proxy: TextDocumentEditingProxy) {
        handleTextDidChange(proxy: proxy)
        let delta = buffer.insertSpace()
        apply(delta: delta, to: proxy)
    }

    public func insertNewline(proxy: TextDocumentEditingProxy) {
        handleTextDidChange(proxy: proxy)
        let delta = buffer.insertNewline()
        apply(delta: delta, to: proxy)
    }

    public func deleteBackward(proxy: TextDocumentEditingProxy) {
        handleTextDidChange(proxy: proxy)
        let delta = buffer.deleteBackward()
        apply(delta: delta, to: proxy)
    }

    /// Clears only TransKey's local active composition buffer without deleting host document text.
    public func clearTrackedComposition() {
        buffer.clear()
        hasObservedHostContext = false
    }

    public func resolveTextForTranslation(proxy: TextDocumentEditingProxy) -> String {
        guard !proxy.isSecureTextEntryEnabled else { return "" }
        let context = proxy.documentContextBeforeInput
        if hasObservedHostContext && context == nil { return "" }
        return buffer.resolveTextForTranslation(documentContextBeforeInput: context)
    }

    /// Evaluates whether the active Vietnamese composition can be safely replaced in the host field.
    public func replacementPlan(for proxy: TextDocumentEditingProxy) -> ReplacementPlan {
        guard !proxy.isSecureTextEntryEnabled else {
            return .unsafe(reason: "Replace is disabled in secure text fields.")
        }

        guard !buffer.fullText.isEmpty else {
            return .unsafe(reason: "No tracked composition to replace. Use Insert instead.")
        }

        if requireVerifiedContextForReplace, proxy.documentContextBeforeInput == nil {
            return .unsafe(
                reason: "Host text context is unavailable. Use Insert so surrounding text cannot be deleted accidentally."
            )
        }

        return buffer.replacementPlan(documentContextBeforeInput: proxy.documentContextBeforeInput)
    }

    public func canSafelyReplace(in proxy: TextDocumentEditingProxy) -> Bool {
        if case .safe = replacementPlan(for: proxy) {
            return true
        }
        return false
    }

    /// Inserts translated Chinese text at the current cursor position without deleting host text.
    @discardableResult
    public func insertTranslation(_ translatedText: String, into proxy: TextDocumentEditingProxy) -> InsertActionOutcome {
        let trimmed = translatedText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return .skippedEmpty
        }

        let prefix: String
        if let before = proxy.documentContextBeforeInput,
           let last = before.last,
           !last.isWhitespace,
           last != "\n" {
            prefix = " "
        } else {
            prefix = ""
        }

        let payload = prefix + trimmed
        proxy.insertText(payload)
        buffer.markCommitted()
        return .inserted(text: payload)
    }

    /// Safely replaces only the verified active Vietnamese composition with the Chinese translation.
    @discardableResult
    public func replaceWithTranslation(_ translatedText: String, in proxy: TextDocumentEditingProxy) -> ReplaceActionOutcome {
        let trimmed = translatedText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return .cannotReplace(reason: "No translated text available to replace.")
        }

        let plan = replacementPlan(for: proxy)
        switch plan {
        case .safe(let deleteCount):
            for _ in 0..<deleteCount {
                proxy.deleteBackward()
            }
            proxy.insertText(trimmed)
            buffer.markCommitted()
            return .replaced(deletedCount: deleteCount, insertedText: trimmed)
        case .unsafe(let reason):
            return .cannotReplace(reason: reason)
        }
    }

    public func shouldAutoCapitalize(proxy: TextDocumentEditingProxy, autoCapitalizeEnabled: Bool) -> Bool {
        guard autoCapitalizeEnabled else { return false }
        if proxy.isSecureTextEntryEnabled { return false }
        guard let before = proxy.documentContextBeforeInput else {
            return buffer.fullText.isEmpty
        }
        let trimmed = before.trimmingCharacters(in: .whitespaces)
        if trimmed.isEmpty { return true }
        guard let last = trimmed.last else { return true }
        return last == "." || last == "?" || last == "!" || last == "\n"
    }

    private func apply(delta: TextDelta, to proxy: TextDocumentEditingProxy) {
        if delta.deleteBackwardCount > 0 {
            for _ in 0..<delta.deleteBackwardCount {
                proxy.deleteBackward()
            }
        }
        if !delta.insertText.isEmpty {
            proxy.insertText(delta.insertText)
        }
    }
}
