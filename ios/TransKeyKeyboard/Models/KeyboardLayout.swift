import UIKit
import TransKeyCore

enum KeyboardLayout {
    static func rows(
        for page: KeyboardPage,
        shiftState: ShiftState,
        needsGlobeKey: Bool,
        returnKeyTitle: String
    ) -> [[KeyDefinition]] {
        switch page {
        case .letters:
            return letterRows(
                uppercase: shiftState.isUppercase,
                needsGlobeKey: needsGlobeKey,
                returnKeyTitle: returnKeyTitle
            )
        case .numbers:
            return numberRows(
                needsGlobeKey: needsGlobeKey,
                returnKeyTitle: returnKeyTitle
            )
        case .symbols:
            return symbolRows(
                needsGlobeKey: needsGlobeKey,
                returnKeyTitle: returnKeyTitle
            )
        }
    }

    private static func letterRows(
        uppercase: Bool,
        needsGlobeKey: Bool,
        returnKeyTitle: String
    ) -> [[KeyDefinition]] {
        let mapChar: (String) -> KeyDefinition = { raw in
            let label = uppercase ? raw.uppercased() : raw
            return KeyDefinition(title: label, action: .character(label))
        }

        let row1 = ["q", "w", "e", "r", "t", "y", "u", "i", "o", "p"].map(mapChar)
        let row2 = ["a", "s", "d", "f", "g", "h", "j", "k", "l"].map(mapChar)

        var row3: [KeyDefinition] = [
            KeyDefinition(title: "", action: .shift, widthMultiplier: 1.45, isSystemKey: true, accessibilityLabel: "Shift")
        ]
        row3.append(contentsOf: ["z", "x", "c", "v", "b", "n", "m"].map(mapChar))
        row3.append(
            KeyDefinition(title: "", action: .backspace, widthMultiplier: 1.45, isSystemKey: true, accessibilityLabel: "Delete")
        )

        let row4 = bottomRow(
            modeTitle: "123",
            modeTarget: .numbers,
            needsGlobeKey: needsGlobeKey,
            returnKeyTitle: returnKeyTitle
        )

        return [row1, row2, row3, row4]
    }

    private static func numberRows(
        needsGlobeKey: Bool,
        returnKeyTitle: String
    ) -> [[KeyDefinition]] {
        let charKey: (String) -> KeyDefinition = { ch in
            KeyDefinition(title: ch, action: .character(ch))
        }

        let row1 = ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0"].map(charKey)
        let row2 = ["-", "/", ":", ";", "(", ")", "$", "&", "@", "\""].map(charKey)

        var row3: [KeyDefinition] = [
            KeyDefinition(title: "#+=", action: .switchPage(.symbols), widthMultiplier: 1.45, isSystemKey: true, accessibilityLabel: "Symbols")
        ]
        row3.append(contentsOf: [".", ",", "?", "!", "'", "~", "_"].map(charKey))
        row3.append(
            KeyDefinition(title: "", action: .backspace, widthMultiplier: 1.45, isSystemKey: true, accessibilityLabel: "Delete")
        )

        let row4 = bottomRow(
            modeTitle: "ABC",
            modeTarget: .letters,
            needsGlobeKey: needsGlobeKey,
            returnKeyTitle: returnKeyTitle
        )

        return [row1, row2, row3, row4]
    }

    private static func symbolRows(
        needsGlobeKey: Bool,
        returnKeyTitle: String
    ) -> [[KeyDefinition]] {
        let charKey: (String) -> KeyDefinition = { ch in
            KeyDefinition(title: ch, action: .character(ch))
        }

        let row1 = ["[", "]", "{", "}", "#", "%", "^", "*", "+", "="].map(charKey)
        let row2 = ["_", "\\", "|", "~", "<", ">", "€", "£", "¥", "•"].map(charKey)

        var row3: [KeyDefinition] = [
            KeyDefinition(title: "123", action: .switchPage(.numbers), widthMultiplier: 1.45, isSystemKey: true, accessibilityLabel: "Numbers")
        ]
        row3.append(contentsOf: [".", ",", "?", "!", "'", ":", ";"].map(charKey))
        row3.append(
            KeyDefinition(title: "", action: .backspace, widthMultiplier: 1.45, isSystemKey: true, accessibilityLabel: "Delete")
        )

        let row4 = bottomRow(
            modeTitle: "ABC",
            modeTarget: .letters,
            needsGlobeKey: needsGlobeKey,
            returnKeyTitle: returnKeyTitle
        )

        return [row1, row2, row3, row4]
    }

    private static func bottomRow(
        modeTitle: String,
        modeTarget: KeyboardPage,
        needsGlobeKey: Bool,
        returnKeyTitle: String
    ) -> [KeyDefinition] {
        var row: [KeyDefinition] = [
            KeyDefinition(
                title: modeTitle,
                action: .switchPage(modeTarget),
                widthMultiplier: 1.4,
                isSystemKey: true,
                accessibilityLabel: modeTitle
            )
        ]

        if needsGlobeKey {
            row.append(
                KeyDefinition(
                    title: "",
                    action: .nextKeyboard,
                    widthMultiplier: 1.15,
                    isSystemKey: true,
                    accessibilityLabel: "Next Keyboard"
                )
            )
        }

        row.append(
            KeyDefinition(
                title: "space",
                action: .space,
                widthMultiplier: needsGlobeKey ? 4.65 : 5.8,
                isSystemKey: false,
                accessibilityLabel: "Space"
            )
        )

        row.append(
            KeyDefinition(
                title: returnKeyTitle,
                action: .returnKey,
                widthMultiplier: 2.0,
                isSystemKey: true,
                accessibilityLabel: returnKeyTitle
            )
        )

        return row
    }

    static func returnKeyTitle(for returnKeyType: UIReturnKeyType?) -> String {
        switch returnKeyType {
        case .send: return "Send"
        case .go: return "Go"
        case .search, .google, .yahoo: return "Search"
        case .done: return "Done"
        case .next: return "Next"
        case .join: return "Join"
        default: return "Return"
        }
    }

    static func isPrimaryReturnAction(for returnKeyType: UIReturnKeyType?) -> Bool {
        switch returnKeyType {
        case .send, .go, .search, .google, .yahoo, .join:
            return true
        default:
            return false
        }
    }
}
