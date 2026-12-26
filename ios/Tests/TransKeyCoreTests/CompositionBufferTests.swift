import XCTest
@testable import TransKeyCore

final class CompositionBufferTests: XCTestCase {
    func testExternalEditsCannotSendOldSourceOrAppendToIt() {
        var buffer = CompositionBuffer()
        _ = buffer.insertText("old", telexEnabled: false)
        XCTAssertEqual(buffer.resolveTextForTranslation(documentContextBeforeInput: "new"), "new")
        XCTAssertEqual(buffer.resolveTextForTranslation(documentContextBeforeInput: "d"), "d")
        buffer.reconcile(documentContextBeforeInput: "new")
        XCTAssertEqual(buffer.resolveTextForTranslation(documentContextBeforeInput: nil), "")
        _ = buffer.insertText("x", telexEnabled: false)
        XCTAssertEqual(buffer.fullText, "x")
    }

    func testAlwaysHiddenContextStillAllowsLocalComposition() {
        var buffer = CompositionBuffer()
        _ = buffer.insertText("hello", telexEnabled: false)
        XCTAssertEqual(buffer.resolveTextForTranslation(documentContextBeforeInput: nil), "hello")
        buffer.invalidateSynchronization()
        XCTAssertEqual(buffer.resolveTextForTranslation(documentContextBeforeInput: nil), "")
    }

    func testTypingVietnameseSentenceTracksTextAndDeltas() {
        var buffer = CompositionBuffer()
        var simulatedHostField = ""

        func apply(_ delta: TextDelta) {
            if delta.deleteBackwardCount > 0 {
                simulatedHostField.removeLast(min(delta.deleteBackwardCount, simulatedHostField.count))
            }
            simulatedHostField.append(delta.insertText)
        }

        for char in "Xin chaof, banj cos muoons laapj ddooij?" {
            if char == " " {
                apply(buffer.insertSpace())
            } else {
                apply(buffer.insertText(String(char), telexEnabled: true))
            }
        }

        XCTAssertEqual(simulatedHostField, "Xin chào, bạn có muốn lập đội?")
        XCTAssertEqual(buffer.trimmedText, "Xin chào, bạn có muốn lập đội?")
    }

    func testBackspaceUpdatesBufferAndActiveWord() {
        var buffer = CompositionBuffer()
        _ = buffer.insertText("x", telexEnabled: true)
        _ = buffer.insertText("i", telexEnabled: true)
        _ = buffer.insertText("n", telexEnabled: true)
        let del = buffer.deleteBackward()
        XCTAssertEqual(del, TextDelta(deleteBackwardCount: 1, insertText: ""))
        XCTAssertEqual(buffer.fullText, "xi")
        XCTAssertEqual(buffer.activeWord, "xi")
    }

    func testSafeReplacementWhenContextMatchesSuffix() {
        var buffer = CompositionBuffer()
        for ch in "Xin chaof" {
            _ = ch == " " ? buffer.insertSpace() : buffer.insertText(String(ch), telexEnabled: true)
        }

        let plan = buffer.replacementPlan(documentContextBeforeInput: "Prev: Xin chào")
        XCTAssertEqual(plan, .safe(deleteCount: "Xin chào".count))
    }

    func testReplacementRejectsTruncatedMatchingContext() {
        var buffer = CompositionBuffer()
        _ = buffer.insertText("Xin chào", telexEnabled: false)
        buffer.reconcile(documentContextBeforeInput: "chào")

        guard case .unsafe = buffer.replacementPlan(documentContextBeforeInput: "chào") else {
            return XCTFail("A matching tail does not verify the entire composition")
        }
    }

    func testUnsafeReplacementWhenCursorMovedExternally() {
        var buffer = CompositionBuffer()
        for ch in "Xin chaof" {
            _ = ch == " " ? buffer.insertSpace() : buffer.insertText(String(ch), telexEnabled: true)
        }

        buffer.reconcile(documentContextBeforeInput: "Completely different text")
        XCTAssertFalse(buffer.isSynchronized)

        let plan = buffer.replacementPlan(documentContextBeforeInput: "Completely different text")
        if case .unsafe = plan {
            // Expected
        } else {
            XCTFail("Expected unsafe replacement plan when host context diverged, got \(plan)")
        }
    }

    func testHostClearResetsBufferAutomatically() {
        var buffer = CompositionBuffer()
        _ = buffer.insertText("abc", telexEnabled: false)
        buffer.reconcile(documentContextBeforeInput: "")
        XCTAssertTrue(buffer.isEmpty)
        XCTAssertTrue(buffer.isSynchronized)
    }

    func testRestrictedHostNilContextAllowsSafeReplacementWhenSynchronized() {
        var buffer = CompositionBuffer()
        for ch in "chaof" {
            _ = buffer.insertText(String(ch), telexEnabled: true)
        }
        buffer.reconcile(documentContextBeforeInput: nil)
        XCTAssertEqual(buffer.replacementPlan(documentContextBeforeInput: nil), .safe(deleteCount: 4))
    }

    func testSecureEntrySuspendsBuffering() {
        var buffer = CompositionBuffer()
        _ = buffer.insertText("secret", telexEnabled: false)
        buffer.setSecureEntry(true)
        XCTAssertTrue(buffer.isEmpty)

        let delta = buffer.insertText("1", telexEnabled: true)
        XCTAssertEqual(delta, TextDelta(deleteBackwardCount: 0, insertText: "1"))
        XCTAssertTrue(buffer.isEmpty)
    }

    func testMarkCommittedPreventsDoubleTranslation() {
        var buffer = CompositionBuffer()
        _ = buffer.insertText("Xin chào", telexEnabled: false)
        buffer.markCommitted()
        XCTAssertTrue(buffer.isEmpty)
    }
}
