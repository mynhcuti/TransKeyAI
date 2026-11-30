import UIKit
import TransKeyCore

enum ReplaceActionOutcome: Equatable {
    case replaced
    case cannotReplace(reason: String)
}

/// Bridges CompositionBuffer and UITextDocumentProxy safely so text insertion,
/// Vietnamese Telex replacement deltas, and Chinese Insert/Replace behave reliably.
final class TextDocumentCoordinator {
    private(set) var buffer = CompositionBuffer()

    var currentBufferText: String {
        buffer.trimmedText
    }

    func updateSecureEntryStatus(proxy: UITextDocumentProxy) {
        let isSecure = proxy.isSecureTextEntry ?? false
        buffer.setSecureEntry(isSecure)
    }

    func handleTextDidChange(proxy: UITextDocumentProxy) {
        updateSecureEntryStatus(proxy: proxy)
        buffer.reconcile(documentContextBeforeInput: proxy.documentContextBeforeInput)
    }

    func insertCharacter(_ text: String, telexEnabled: Bool, proxy: UITextDocumentProxy) {
        let delta = buffer.insertText(text, telexEnabled: telexEnabled)
        apply(delta: delta, to: proxy)
    }

    func insertSpace(proxy: UITextDocumentProxy) {
        let delta = buffer.insertSpace()
        apply(delta: delta, to: proxy)
    }

    func insertNewline(proxy: UITextDocumentProxy) {
        let delta = buffer.insertNewline()
        apply(delta: delta, to: proxy)
    }

    func deleteBackward(proxy: UITextDocumentProxy) {
        let delta = buffer.deleteBackward()
        apply(delta: delta, to: proxy)
    }

    func resolveTextForTranslation(proxy: UITextDocumentProxy) -> String {
        buffer.resolveTextForTranslation(documentContextBeforeInput: proxy.documentContextBeforeInput)
    }

    /// Inserts translated Chinese text at the cursor without deleting original text.
    func insertTranslation(_ translatedText: String, proxy: UITextDocumentProxy) {
        let prefix: String
        if let before = proxy.documentContextBeforeInput,
           let last = before.last,
           !last.isWhitespace,
           last != "\n" {
            prefix = " "
        } else {
            prefix = ""
        }
        proxy.insertText(prefix + translatedText)
        buffer.markCommitted()
    }

    /// Safely deletes only the tracked original Vietnamese text and inserts the Chinese translation.
    func replaceWithTranslation(_ translatedText: String, proxy: UITextDocumentProxy) -> ReplaceActionOutcome {
        let plan = buffer.replacementPlan(documentContextBeforeInput: proxy.documentContextBeforeInput)
        switch plan {
        case .safe(let deleteCount):
            for _ in 0..<deleteCount {
                proxy.deleteBackward()
            }
            proxy.insertText(translatedText)
            buffer.markCommitted()
            return .replaced
        case .unsafe(let reason):
            return .cannotReplace(reason: reason)
        }
    }

    func shouldAutoCapitalize(proxy: UITextDocumentProxy, autoCapitalizeEnabled: Bool) -> Bool {
        guard autoCapitalizeEnabled else { return false }
        if proxy.isSecureTextEntry == true { return false }
        guard let before = proxy.documentContextBeforeInput else {
            return buffer.fullText.isEmpty
        }
        let trimmed = before.trimmingCharacters(in: .whitespaces)
        if trimmed.isEmpty { return true }
        guard let last = trimmed.last else { return true }
        return last == "." || last == "?" || last == "!" || last == "\n"
    }

    private func apply(delta: TextDelta, to proxy: UITextDocumentProxy) {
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
