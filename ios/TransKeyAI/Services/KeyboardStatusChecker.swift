import Foundation
import UIKit

enum KeyboardStatusChecker {
    /// Checks whether the TransKey AI keyboard extension is currently enabled in iOS Settings.
    static func isKeyboardEnabled() -> Bool {
        guard let appBundleID = Bundle.main.bundleIdentifier else {
            return false
        }
        let expectedKeyboardID = appBundleID + ".keyboard"

        if let keyboards = UserDefaults.standard.object(forKey: "AppleKeyboards") as? [String],
           keyboards.contains(where: { $0 == expectedKeyboardID || $0.hasPrefix(expectedKeyboardID) }) {
            return true
        }

        return UITextInputMode.activeInputModes.contains { mode in
            guard let identifier = mode.value(forKey: "identifier") as? String else { return false }
            return identifier.contains(expectedKeyboardID)
        }
    }
}
