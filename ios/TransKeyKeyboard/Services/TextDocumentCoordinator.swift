import UIKit
import TransKeyCore

/// Thin UIKit adapter bridging `UITextDocumentProxy` to the testable Foundation-only `TextDocumentEditingProxy`.
private final class UIKitTextDocumentProxyAdapter: TextDocumentEditingProxy {
    private let proxy: UITextDocumentProxy

    init(_ proxy: UITextDocumentProxy) {
        self.proxy = proxy
    }

    var documentContextBeforeInput: String? {
        proxy.documentContextBeforeInput
    }

    var documentContextAfterInput: String? {
        proxy.documentContextAfterInput
    }

    var isSecureTextEntryEnabled: Bool {
        proxy.isSecureTextEntry == true
    }

    func insertText(_ text: String) {
        proxy.insertText(text)
    }

    func deleteBackward() {
        proxy.deleteBackward()
    }
}

/// UIKit-facing coordinator delegating all composition tracking, Telex deltas,
/// and safe Insert/Replace rules to `TransKeyCore.TextDocumentSession`.
final class TextDocumentCoordinator {
    let session: TextDocumentSession

    init(session: TextDocumentSession = TextDocumentSession()) {
        self.session = session
    }

    var currentBufferText: String {
        session.currentBufferText
    }

    var rawBufferText: String {
        session.rawBufferText
    }

    func updateSecureEntryStatus(proxy: UITextDocumentProxy) {
        session.updateSecureEntryStatus(proxy: UIKitTextDocumentProxyAdapter(proxy))
    }

    func handleTextDidChange(proxy: UITextDocumentProxy) {
        session.handleTextDidChange(proxy: UIKitTextDocumentProxyAdapter(proxy))
    }

    func insertCharacter(_ text: String, telexEnabled: Bool, proxy: UITextDocumentProxy) {
        session.insertCharacter(text, telexEnabled: telexEnabled, proxy: UIKitTextDocumentProxyAdapter(proxy))
    }

    func insertSpace(proxy: UITextDocumentProxy) {
        session.insertSpace(proxy: UIKitTextDocumentProxyAdapter(proxy))
    }

    func insertNewline(proxy: UITextDocumentProxy) {
        session.insertNewline(proxy: UIKitTextDocumentProxyAdapter(proxy))
    }

    func deleteBackward(proxy: UITextDocumentProxy) {
        session.deleteBackward(proxy: UIKitTextDocumentProxyAdapter(proxy))
    }

    func clearTrackedComposition() {
        session.clearTrackedComposition()
    }

    func resolveTextForTranslation(proxy: UITextDocumentProxy) -> String {
        session.resolveTextForTranslation(proxy: UIKitTextDocumentProxyAdapter(proxy))
    }

    func replacementPlan(proxy: UITextDocumentProxy) -> ReplacementPlan {
        session.replacementPlan(for: UIKitTextDocumentProxyAdapter(proxy))
    }

    func canSafelyReplace(proxy: UITextDocumentProxy) -> Bool {
        session.canSafelyReplace(in: UIKitTextDocumentProxyAdapter(proxy))
    }

    @discardableResult
    func insertTranslation(_ translatedText: String, proxy: UITextDocumentProxy) -> InsertActionOutcome {
        session.insertTranslation(translatedText, into: UIKitTextDocumentProxyAdapter(proxy))
    }

    @discardableResult
    func replaceWithTranslation(_ translatedText: String, proxy: UITextDocumentProxy) -> ReplaceActionOutcome {
        session.replaceWithTranslation(translatedText, in: UIKitTextDocumentProxyAdapter(proxy))
    }

    func shouldAutoCapitalize(proxy: UITextDocumentProxy, autoCapitalizeEnabled: Bool) -> Bool {
        session.shouldAutoCapitalize(
            proxy: UIKitTextDocumentProxyAdapter(proxy),
            autoCapitalizeEnabled: autoCapitalizeEnabled
        )
    }
}
