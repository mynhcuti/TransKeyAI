import Foundation

public enum KeyboardPage: Equatable, Sendable {
    case letters
    case numbers
    case symbols
}

public enum ShiftState: Equatable, Sendable {
    case off
    case shifted
    case capsLock

    public var isUppercase: Bool {
        self != .off
    }
}

/// Pure, unit-testable state machine managing keyboard page switching,
/// Shift / Caps Lock transitions, and post-punctuation layout restoration.
public struct KeyboardStateMachine: Equatable, Sendable {
    public private(set) var page: KeyboardPage
    public private(set) var shiftState: ShiftState
    private var lastShiftTapTime: TimeInterval?

    public static let capsLockDoubleTapInterval: TimeInterval = 0.35

    public init(page: KeyboardPage = .letters, shiftState: ShiftState = .off) {
        self.page = page
        self.shiftState = shiftState
    }

    /// Toggles Shift: off -> shifted; quick second tap -> capsLock; otherwise -> off.
    public mutating func handleShiftTap(at timestamp: TimeInterval) {
        if shiftState == .shifted,
           let previous = lastShiftTapTime,
           (timestamp - previous) >= 0,
           (timestamp - previous) < Self.capsLockDoubleTapInterval {
            shiftState = .capsLock
        } else if shiftState == .off {
            shiftState = .shifted
        } else {
            shiftState = .off
        }
        lastShiftTapTime = timestamp
    }

    /// Consumes single-shot Shift after typing a letter; keeps Caps Lock active.
    public mutating func handleCharacterInserted() {
        if page == .letters && shiftState == .shifted {
            shiftState = .off
        }
    }

    /// Switches keyboard page while preserving Shift state for when the user returns to letters.
    public mutating func switchPage(to newPage: KeyboardPage) {
        page = newPage
    }

    /// Restores the letter layout when Space is pressed from numbers or symbols (standard iOS behavior).
    /// Returns true if the active page changed.
    @discardableResult
    public mutating func handleSpaceInserted() -> Bool {
        if page != .letters {
            page = .letters
            return true
        }
        return false
    }

    /// Restores the letter layout when Return is pressed from numbers or symbols.
    /// Returns true if the active page changed.
    @discardableResult
    public mutating func handleReturnInserted() -> Bool {
        if page != .letters {
            page = .letters
            return true
        }
        return false
    }

    /// Applies sentence-start auto-capitalization without overriding Caps Lock or non-letter pages.
    public mutating func applyAutoCapitalization(shouldCapitalize: Bool) {
        guard page == .letters, shiftState != .capsLock else { return }
        shiftState = shouldCapitalize ? .shifted : .off
    }
}
