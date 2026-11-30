# Milestone 1 — Native iOS Keyboard Foundation

This document summarizes the **TransKey AI** native iOS Custom Keyboard Extension foundation, its modular architecture, bug fixes from code review, current limitations, and verification status.

---

## 1. Implemented Keyboard Features

### Layouts & Keys (`ios/TransKeyKeyboard/`)
- **QWERTY Letters** (`.letters`): 4-row native iOS proportions with centered home row (`a–l`), lowercase by default, responsive width-ratio Auto Layout.
- **Shift & Caps Lock**: Single tap engages single-character uppercase (`.shifted`), quick double tap (< 0.35s) engages `.capsLock`, and single tap turns it off. Auto-capitalization applies at sentence boundaries without overriding `.capsLock` or running in secure password fields.
- **Numbers (`123`) & Symbols (`#+=`)**: Full digit, punctuation, and symbol layouts with automatic restoration back to `.letters` when pressing **Space** or **Return**.
- **Backspace**: Supports both single tap and hold-to-repeat deletion, with repeat timers stopped on release, cancel, `viewWillDisappear`, and `deinit`, and duplicate-tap suppression after a hold repeat.
- **Space & Return**: Context-aware Return key label (`Send`, `Go`, `Search`, `Done`, `Next`, `Join`, `Return`) derived from `textDocumentProxy.returnKeyType`.
- **Globe / Next Keyboard**: Respects `needsInputModeSwitchKey` and wires Apple's `UIInputViewController.handleInputModeList(from:with:)` on `.allTouchEvents`.
- **Adaptive Light & Dark Mode**: Dynamic `UIColor { trait in ... }` palette in `KeyboardTheme.swift` with clean rounded keys and press-scale feedback.

### Vietnamese Input Foundation (`ios/Shared/Input/`)
- **`VietnameseTelexEngine.swift`**: Pure `Foundation` Telex composition engine supporting tone marks (`s/f/r/x/j/z`), vowel/consonant diacritics (`aa/aw/ee/oo/ow/uw/uow/dd/w`), Vietnamese tone placement rules (`qu-`/`gi-` glides, `ươ`/`uô`), uppercase preservation, and double-key undo for common English/gaming words (`boss`, `buff`, `miss`, `gg`).
- **`CompositionBuffer.swift`**: Tracks active-turn user text and emits exact `TextDelta(deleteBackwardCount, insertText)` updates for `UITextDocumentProxy` without assuming unlimited host document context.
- **Secure Text Entry**: Immediately suspends and clears `CompositionBuffer` whenever `textDocumentProxy.isSecureTextEntry == true` so passwords are never buffered.
- **Honest Vietnamese Status**: Telex core logic is modular and covered by `XCTest` unit tests, but real-world iOS typing latency and edge cases across third-party apps have **not** yet been verified on a physical iPhone.

---

## 2. Modular Architecture

| Layer | Location | Responsibility |
| --- | --- | --- |
| Keyboard State | `ios/Shared/Input/KeyboardStateMachine.swift` | Page switching, Shift/Caps Lock, post-Space/Return layout restoration |
| Vietnamese Input | `ios/Shared/Input/VietnameseTelexEngine.swift` | Pure Telex diacritic & tone composition |
| Text Buffer | `ios/Shared/Input/CompositionBuffer.swift` | Active-turn tracking, minimal deltas, host reconciliation, safe replacement checks |
| Proxy Coordinator | `ios/TransKeyKeyboard/Services/TextDocumentCoordinator.swift` | Applies `TextDelta` to `UITextDocumentProxy`, auto-cap & secure-entry checks |
| Layout Spec | `ios/TransKeyKeyboard/Models/KeyboardLayout.swift`, `KeyDefinition.swift` | Row definitions, width weights, Return key labels |
| UI Components | `ios/TransKeyKeyboard/Components/KeyButton.swift`, `Views/KeyboardRowsView.swift` | In-place Shift updates, non-teardown rendering, repeat-safe Backspace |
| Theme | `ios/TransKeyKeyboard/Utilities/KeyboardTheme.swift` | Light/Dark adaptive colors and radii |
| Controller | `ios/TransKeyKeyboard/KeyboardViewController.swift` | `UIInputViewController` lifecycle, Globe switching, coordinator wiring |
| Companion App | `ios/TransKeyAI/` | SwiftUI onboarding, iOS Settings setup guide, Privacy disclosure, Sandbox |

### Key Stability Fixes Made During Foundation Audit
1. **Eliminated view teardown on every keystroke**: `KeyboardRowsView.render(...)` now rebuilds subviews only when `page`, `needsGlobeKey`, or `returnKeyTitle` changes, and updates Shift state in-place — fixing hold-to-repeat Backspace interruption and mid-tap flicker.
2. **Prevented duplicate Backspace on hold release**: `KeyButton` suppresses the trailing `.touchUpInside` tap when a repeat timer already fired.
3. **Preserved Shift active highlight color**: `KeyButton.isHighlighted` now restores `restingBackgroundColor()` so active Shift/Caps Lock stays highlighted after release.
4. **Extracted `KeyboardStateMachine`**: Moved page/Shift/layout-restoration logic into `TransKeyCore` for unit testing and default lowercase initialization.

---

## 3. Extension Configuration & Permissions

- **Targets (`ios/project.yml`)**: `TransKeyAI` (`com.transkeyai.app`) embeds `TransKeyKeyboard` (`com.transkeyai.app.keyboard`); both link `TransKeyCore` (`APPLICATION_EXTENSION_API_ONLY = YES`).
- **Info.plist (`ios/TransKeyKeyboard/Info.plist`)**: Declares `com.apple.keyboard-service`, `PrimaryLanguage = vi`, `IsASCIICapable = true`, `NSExtensionPrincipalClass = $(PRODUCT_MODULE_NAME).KeyboardViewController`.
- **Full Access (`RequestsOpenAccess`)**:
  - **Offline typing requires NO Full Access**: Normal QWERTY and Vietnamese Telex typing work completely offline with Full Access OFF.
  - **Future online translation & App Group sync**: `RequestsOpenAccess = true` and `group.com.transkeyai.shared` are declared in the manifest because later translation milestones require HTTPS requests and shared settings between the Main App and Keyboard Extension. The keyboard never sends keystrokes automatically.

---

## 4. Current Limitations & Next Milestone

- **Remote macOS CI prepared, not yet executed**: `.github/workflows/ios-build.yml` has been hardened (least-privilege `permissions: contents: read`, `plutil -lint`, dynamic `xcrun simctl` simulator discovery, `PlistBuddy` appex/bundle-ID verification), but **no GitHub remote is configured yet**, so Xcode compilation and `XCTest` have not been executed yet.
- **Not yet verified on physical iPhone**: Touch ergonomics, portrait/landscape heights, Globe switching, and third-party game chat compatibility require device testing (see [docs/IOS-SETUP.md](./IOS-SETUP.md) and [docs/TESTING.md](./TESTING.md)).
- **Recommended Next Step**: Push `main` to GitHub to run `.github/workflows/ios-build.yml` on `macos-15`, inspect actual `swift test` and `xcodebuild test` results, fix any macOS compiler findings if any arise, and then proceed to physical iPhone testing.
