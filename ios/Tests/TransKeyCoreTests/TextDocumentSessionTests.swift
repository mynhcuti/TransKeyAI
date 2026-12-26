import XCTest
@testable import TransKeyCore

/// In-memory `TextDocumentEditingProxy` simulating a real host text field with cursor position,
/// surrounding before/after text, external mutations, secure fields, and unavailable (`nil`) context.
private final class MockTextDocumentProxy: TextDocumentEditingProxy {
    var beforeCursor: String?
    var afterCursor: String?
    var isSecureTextEntryEnabled: Bool = false
    private(set) var deleteCallCount: Int = 0
    private(set) var insertCallCount: Int = 0

    init(beforeCursor: String? = "", afterCursor: String? = nil, isSecure: Bool = false) {
        self.beforeCursor = beforeCursor
        self.afterCursor = afterCursor
        self.isSecureTextEntryEnabled = isSecure
    }

    var documentContextBeforeInput: String? { beforeCursor }
    var documentContextAfterInput: String? { afterCursor }

    var combinedText: String {
        (beforeCursor ?? "") + (afterCursor ?? "")
    }

    func insertText(_ text: String) {
        insertCallCount += 1
        if beforeCursor != nil {
            beforeCursor?.append(text)
        } else {
            // Even when host does not expose readable context, insertion still emits text.
            insertedWhileContextNil.append(text)
        }
    }

    private(set) var insertedWhileContextNil: String = ""

    func deleteBackward() {
        deleteCallCount += 1
        if var current = beforeCursor, !current.isEmpty {
            current.removeLast()
            beforeCursor = current
        }
    }
}

final class TextDocumentSessionTests: XCTestCase {
    func testHostChangeBeforeCallbackCannotApplyOldTelexDeletion() {
        let proxy = MockTextDocumentProxy()
        let session = TextDocumentSession()
        session.insertCharacter("a", telexEnabled: true, proxy: proxy)
        proxy.beforeCursor = "other"
        session.insertCharacter("s", telexEnabled: true, proxy: proxy)
        XCTAssertEqual(proxy.beforeCursor, "others")
        XCTAssertEqual(proxy.deleteCallCount, 0)
        XCTAssertEqual(session.currentBufferText, "s")
    }

    func testLossOfReadableContextDoesNotReusePreviousDocument() {
        let proxy = MockTextDocumentProxy()
        let session = TextDocumentSession()
        session.insertCharacter("abc", telexEnabled: false, proxy: proxy)
        proxy.beforeCursor = nil
        XCTAssertEqual(session.resolveTextForTranslation(proxy: proxy), "")
        session.handleTextDidChange(proxy: proxy)
        XCTAssertTrue(session.currentBufferText.isEmpty)
        session.clearTrackedComposition()
        session.insertCharacter("new", telexEnabled: false, proxy: proxy)
        XCTAssertEqual(session.resolveTextForTranslation(proxy: proxy), "new")
    }

    // MARK: - Text Insertion Tests

    func testInsertAtCursorPreservesSurroundingText() {
        let proxy = MockTextDocumentProxy(beforeCursor: "Team: Xin chào", afterCursor: " [ready]")
        let session = TextDocumentSession()

        let outcome = session.insertTranslation("你好", into: proxy)
        XCTAssertEqual(outcome, .inserted(text: " 你好"))
        XCTAssertEqual(proxy.beforeCursor, "Team: Xin chào 你好")
        XCTAssertEqual(proxy.afterCursor, " [ready]")
        XCTAssertEqual(proxy.combinedText, "Team: Xin chào 你好 [ready]")
        XCTAssertEqual(proxy.deleteCallCount, 0)
    }

    func testInsertAfterSpaceOrEmptyFieldDoesNotAddExtraSpace() {
        let emptyProxy = MockTextDocumentProxy(beforeCursor: "", afterCursor: nil)
        let session = TextDocumentSession()
        XCTAssertEqual(session.insertTranslation("你好", into: emptyProxy), .inserted(text: "你好"))
        XCTAssertEqual(emptyProxy.beforeCursor, "你好")

        let spacedProxy = MockTextDocumentProxy(beforeCursor: "Hi ", afterCursor: nil)
        XCTAssertEqual(session.insertTranslation("你好", into: spacedProxy), .inserted(text: "你好"))
        XCTAssertEqual(spacedProxy.beforeCursor, "Hi 你好")
    }

    func testInsertEmptyOrWhitespaceResultIsNoOp() {
        let proxy = MockTextDocumentProxy(beforeCursor: "Xin chào", afterCursor: "!")
        let session = TextDocumentSession()

        XCTAssertEqual(session.insertTranslation("   \n ", into: proxy), .skippedEmpty)
        XCTAssertEqual(proxy.insertCallCount, 0)
        XCTAssertEqual(proxy.deleteCallCount, 0)
        XCTAssertEqual(proxy.combinedText, "Xin chào!")
    }

    func testInsertWithMissingDocumentContextInsertsCleanly() {
        let proxy = MockTextDocumentProxy(beforeCursor: nil, afterCursor: nil)
        let session = TextDocumentSession()

        let outcome = session.insertTranslation("你好", into: proxy)
        XCTAssertEqual(outcome, .inserted(text: "你好"))
        XCTAssertEqual(proxy.insertedWhileContextNil, "你好")
        XCTAssertEqual(proxy.deleteCallCount, 0)
    }

    // MARK: - Text Replacement Tests

    func testSafeCompositionReplacementDeletesOnlyTrackedCompositionAndPreservesSurroundingText() {
        let proxy = MockTextDocumentProxy(beforeCursor: "[All] ", afterCursor: " (gg)")
        let session = TextDocumentSession()

        for ch in "Xin chaof" {
            if ch == " " {
                session.insertSpace(proxy: proxy)
            } else {
                session.insertCharacter(String(ch), telexEnabled: true, proxy: proxy)
            }
        }

        XCTAssertEqual(proxy.beforeCursor, "[All] Xin chào")
        XCTAssertTrue(session.canSafelyReplace(in: proxy))

        let outcome = session.replaceWithTranslation("你好", in: proxy)
        XCTAssertEqual(outcome, .replaced(deletedCount: "Xin chào".count, insertedText: "你好"))
        XCTAssertEqual(proxy.beforeCursor, "[All] 你好")
        XCTAssertEqual(proxy.afterCursor, " (gg)")
        XCTAssertEqual(proxy.combinedText, "[All] 你好 (gg)")
        XCTAssertTrue(session.currentBufferText.isEmpty)
    }

    func testCursorMovementDisablesReplaceAndPreventsAccidentalDeletion() {
        let proxy = MockTextDocumentProxy(beforeCursor: "", afterCursor: nil)
        let session = TextDocumentSession()

        for ch in "Xin chaof" {
            if ch == " " {
                session.insertSpace(proxy: proxy)
            } else {
                session.insertCharacter(String(ch), telexEnabled: true, proxy: proxy)
            }
        }
        let deletesDuringTyping = proxy.deleteCallCount

        // User taps into the middle of the sentence ("Xin |" + "chào")
        proxy.beforeCursor = "Xin "
        proxy.afterCursor = "chào"
        session.handleTextDidChange(proxy: proxy)

        XCTAssertFalse(session.canSafelyReplace(in: proxy))
        let outcome = session.replaceWithTranslation("你好", in: proxy)
        if case .cannotReplace = outcome {
            // Expected
        } else {
            XCTFail("Expected .cannotReplace after cursor movement, got \(outcome)")
        }
        XCTAssertEqual(proxy.deleteCallCount, deletesDuringTyping)
        XCTAssertEqual(proxy.combinedText, "Xin chào")
    }

    func testExternalHostTextChangeDisablesReplaceAndProtectsUnrelatedText() {
        let proxy = MockTextDocumentProxy(beforeCursor: "", afterCursor: nil)
        let session = TextDocumentSession()

        for ch in "chaof" {
            session.insertCharacter(String(ch), telexEnabled: true, proxy: proxy)
        }
        let deletesDuringTyping = proxy.deleteCallCount

        // Host app mutates the text field externally
        proxy.beforeCursor = "System announcement: keep this text"
        session.handleTextDidChange(proxy: proxy)

        XCTAssertFalse(session.canSafelyReplace(in: proxy))
        let outcome = session.replaceWithTranslation("你好", in: proxy)
        if case .cannotReplace = outcome {
            // Expected
        } else {
            XCTFail("Expected .cannotReplace after external host text mutation, got \(outcome)")
        }
        XCTAssertEqual(proxy.deleteCallCount, deletesDuringTyping)
        XCTAssertEqual(proxy.beforeCursor, "System announcement: keep this text")
    }

    func testUnavailableNilContextDisablesReplaceByDefault() {
        let proxy = MockTextDocumentProxy(beforeCursor: nil, afterCursor: nil)
        let session = TextDocumentSession()

        for ch in "Xin chaof" {
            if ch == " " {
                session.insertSpace(proxy: proxy)
            } else {
                session.insertCharacter(String(ch), telexEnabled: true, proxy: proxy)
            }
        }
        let deletesDuringTyping = proxy.deleteCallCount

        XCTAssertFalse(session.canSafelyReplace(in: proxy))
        let outcome = session.replaceWithTranslation("你好", in: proxy)
        if case .cannotReplace = outcome {
            // Expected
        } else {
            XCTFail("Expected .cannotReplace when host context is unavailable, got \(outcome)")
        }
        XCTAssertEqual(proxy.deleteCallCount, deletesDuringTyping)
    }

    func testUntrackedPreexistingHostTextCannotBeReplacedButCanBeTranslatedAndInserted() {
        // User switched into TransKey after typing with another keyboard
        let proxy = MockTextDocumentProxy(beforeCursor: "Xin chào bạn", afterCursor: nil)
        let session = TextDocumentSession()

        XCTAssertEqual(session.resolveTextForTranslation(proxy: proxy), "Xin chào bạn")
        XCTAssertFalse(session.canSafelyReplace(in: proxy))

        let replaceOutcome = session.replaceWithTranslation("你好朋友", in: proxy)
        if case .cannotReplace = replaceOutcome {
            // Expected — TransKey never deletes text it did not compose
        } else {
            XCTFail("Expected .cannotReplace for untracked host text, got \(replaceOutcome)")
        }
        XCTAssertEqual(proxy.deleteCallCount, 0)
        XCTAssertEqual(proxy.beforeCursor, "Xin chào bạn")

        let insertOutcome = session.insertTranslation("你好朋友", into: proxy)
        XCTAssertEqual(insertOutcome, .inserted(text: " 你好朋友"))
        XCTAssertEqual(proxy.beforeCursor, "Xin chào bạn 你好朋友")
    }

    func testClearTrackedCompositionDoesNotDeleteHostText() {
        let proxy = MockTextDocumentProxy(beforeCursor: "", afterCursor: nil)
        let session = TextDocumentSession()
        for ch in "abc" {
            session.insertCharacter(String(ch), telexEnabled: false, proxy: proxy)
        }
        session.clearTrackedComposition()

        XCTAssertTrue(session.currentBufferText.isEmpty)
        XCTAssertEqual(proxy.beforeCursor, "abc")
        XCTAssertEqual(proxy.deleteCallCount, 0)
    }

    func testSecureFieldBlocksTranslationResolutionAndReplacement() {
        let proxy = MockTextDocumentProxy(beforeCursor: "mySecret123", afterCursor: nil, isSecure: true)
        let session = TextDocumentSession()
        session.updateSecureEntryStatus(proxy: proxy)

        session.insertCharacter("a", telexEnabled: true, proxy: proxy)
        XCTAssertTrue(session.currentBufferText.isEmpty)
        XCTAssertEqual(session.resolveTextForTranslation(proxy: proxy), "")
        XCTAssertFalse(session.canSafelyReplace(in: proxy))
    }
}
