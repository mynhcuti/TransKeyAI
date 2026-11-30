import XCTest
@testable import TransKeyCore

final class KeyboardStateMachineTests: XCTestCase {
    func testDefaultsToLowercaseLetters() {
        let sm = KeyboardStateMachine()
        XCTAssertEqual(sm.page, .letters)
        XCTAssertEqual(sm.shiftState, .off)
        XCTAssertFalse(sm.shiftState.isUppercase)
    }

    func testSingleShiftTapAppliesOnceThenReturnsToLowercase() {
        var sm = KeyboardStateMachine()
        sm.handleShiftTap(at: 10.0)
        XCTAssertEqual(sm.shiftState, .shifted)
        XCTAssertTrue(sm.shiftState.isUppercase)

        sm.handleCharacterInserted()
        XCTAssertEqual(sm.shiftState, .off)
    }

    func testDoubleShiftTapEnablesCapsLockAndPersistsAcrossCharacters() {
        var sm = KeyboardStateMachine()
        sm.handleShiftTap(at: 10.0)
        sm.handleShiftTap(at: 10.2)
        XCTAssertEqual(sm.shiftState, .capsLock)

        sm.handleCharacterInserted()
        sm.handleCharacterInserted()
        XCTAssertEqual(sm.shiftState, .capsLock)

        // Single tap turns Caps Lock off
        sm.handleShiftTap(at: 12.0)
        XCTAssertEqual(sm.shiftState, .off)
    }

    func testSlowSecondShiftTapTurnsShiftOffInsteadOfCapsLock() {
        var sm = KeyboardStateMachine()
        sm.handleShiftTap(at: 10.0)
        sm.handleShiftTap(at: 11.0)
        XCTAssertEqual(sm.shiftState, .off)
    }

    func testLayoutSwitchingPreservesShiftStateAndRestoresOnSpaceOrReturn() {
        var sm = KeyboardStateMachine()
        sm.handleShiftTap(at: 1.0)
        sm.handleShiftTap(at: 1.15)
        XCTAssertEqual(sm.shiftState, .capsLock)

        sm.switchPage(to: .numbers)
        XCTAssertEqual(sm.page, .numbers)
        XCTAssertEqual(sm.shiftState, .capsLock)

        sm.switchPage(to: .symbols)
        XCTAssertEqual(sm.page, .symbols)

        let restoredOnSpace = sm.handleSpaceInserted()
        XCTAssertTrue(restoredOnSpace)
        XCTAssertEqual(sm.page, .letters)
        XCTAssertEqual(sm.shiftState, .capsLock)

        sm.switchPage(to: .numbers)
        let restoredOnReturn = sm.handleReturnInserted()
        XCTAssertTrue(restoredOnReturn)
        XCTAssertEqual(sm.page, .letters)
    }

    func testAutoCapitalizationRespectsCapsLockAndNonLetterPages() {
        var sm = KeyboardStateMachine()
        sm.applyAutoCapitalization(shouldCapitalize: true)
        XCTAssertEqual(sm.shiftState, .shifted)

        sm.applyAutoCapitalization(shouldCapitalize: false)
        XCTAssertEqual(sm.shiftState, .off)

        // Caps Lock must not be overridden
        sm.handleShiftTap(at: 5.0)
        sm.handleShiftTap(at: 5.1)
        sm.applyAutoCapitalization(shouldCapitalize: false)
        XCTAssertEqual(sm.shiftState, .capsLock)

        // Non-letter pages ignore auto-cap
        var numSm = KeyboardStateMachine(page: .numbers, shiftState: .off)
        numSm.applyAutoCapitalization(shouldCapitalize: true)
        XCTAssertEqual(numSm.shiftState, .off)
    }
}
