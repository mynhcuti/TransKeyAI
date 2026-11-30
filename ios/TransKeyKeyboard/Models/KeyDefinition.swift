import CoreGraphics
import Foundation
import TransKeyCore

enum KeyAction: Equatable {
    case character(String)
    case shift
    case backspace
    case switchPage(KeyboardPage)
    case nextKeyboard
    case space
    case returnKey
}

struct KeyDefinition: Equatable {
    let title: String
    let action: KeyAction
    let widthMultiplier: CGFloat
    let isSystemKey: Bool
    let accessibilityLabel: String

    init(
        title: String,
        action: KeyAction,
        widthMultiplier: CGFloat = 1.0,
        isSystemKey: Bool = false,
        accessibilityLabel: String? = nil
    ) {
        self.title = title
        self.action = action
        self.widthMultiplier = widthMultiplier
        self.isSystemKey = isSystemKey
        self.accessibilityLabel = accessibilityLabel ?? title
    }
}
