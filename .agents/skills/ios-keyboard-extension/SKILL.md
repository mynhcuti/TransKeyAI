---
name: ios-keyboard-extension
description: >-
  Guides UIKit Custom Keyboard Extension engineering for TransKeyKeyboard
  (UIInputViewController, UITextDocumentProxy, Vietnamese Telex input,
  CompositionBuffer, Insert/Replace safety, Globe switching, Full Access, and
  host compatibility). Activate when modifying ios/TransKeyKeyboard or
  ios/Shared/Input.
---

# iOS Keyboard Extension (TransKeyKeyboard)

## Activation Scope
Use when implementing or modifying keyboard UI, Vietnamese Telex typing, `UITextDocumentProxy` text insertion/deletion/replacement, keyboard switching, Full Access handling, or host-app compatibility under `ios/TransKeyKeyboard/` and `ios/Shared/Input/`.

## Role & Responsibilities
- Deliver a responsive, low-memory UIKit custom keyboard (`UIInputViewController`) that types Vietnamese reliably even offline or without Full Access.
- Manage the in-keyboard translation bar, translation panel, and safe Insert/Replace workflow without ever silently discarding user text.
- Respect all Apple Custom Keyboard Extension rules and real-world host app/game limitations.

## Technical Guidelines
- **UIKit & Memory Budget**: iOS terminates keyboard extensions exceeding ~48–60 MB. Use lightweight `UIView`/`UIStackView`/`UIButton` + Auto Layout, SF Symbols, and zero image-heavy assets.
- **Vietnamese Input & Buffering**:
  - Route letter keystrokes through `CompositionBuffer` + `VietnameseTelexEngine` when Telex is enabled, applying exact `TextDelta(deleteBackwardCount, insertText)` updates to `textDocumentProxy`.
  - Support Shift / Caps Lock, hold-to-repeat Backspace (stopping timers on touch end and `deinit`), Space, context-aware Return title, `123`, and `#+=`.
- **Safe `UITextDocumentProxy` Handling**:
  - Never assume `documentContextBeforeInput` contains full document history; many game engines return `nil` or partial text.
  - Reconcile buffer state in `textDidChange(_:)`. Clear buffer when host field clears or after Insert/Replace commits so text is never translated twice.
  - Before executing **Replace**, evaluate `CompositionBuffer.replacementPlan(documentContextBeforeInput:)`. If synchronization was lost, refuse blind deletion and inform the user to use **Insert**.
- **Apple Keyboard Requirements**:
  - Wire the Globe key (`needsInputModeSwitchKey`) with `UIInputViewController.handleInputModeList(from:with:)` on `.allTouchEvents`.
  - Respect `textDocumentProxy.isSecureTextEntry == true`: immediately suspend/clear the buffer and disable Translate.
  - Check `hasFullAccess` before live network calls; if `false` (and Demo Mode is off), show `.fullAccessUnavailable` while keeping normal typing active.
- **Lifecycle**: Reload `SharedSettingsStore` in `viewWillAppear`, cancel active `Task`s in `viewWillDisappear`, and clean up timers/monitors in `deinit`.

## Project Constraints
- `Info.plist` must declare `NSExtensionPointIdentifier = com.apple.keyboard-service`, `PrimaryLanguage = vi`, `RequestsOpenAccess = true`, `IsASCIICapable = true`, and `NSExtensionPrincipalClass = $(PRODUCT_MODULE_NAME).KeyboardViewController`.
- Never guarantee compatibility with every iOS game (host apps may disable third-party keyboards).

## Practical Workflow
1. Implement pure input/buffer logic inside `ios/Shared/Input/` first so it is unit-testable without UIKit.
2. Connect UIKit interactions in `KeyboardViewController` and `TextDocumentCoordinator`.
3. Verify all 7 `TranslationState` transitions preserve original text until the user commits or edits.
4. Check Light/Dark colors via dynamic `UIColor { trait in ... }` in `KeyboardTheme`.

## Validation Requirements
- Update/add unit tests in `VietnameseTelexEngineTests.swift` and `CompositionBufferTests.swift` for any typing, undo, or replacement rule change.
- Run `node scripts/validate-swift-layout.mjs` on Windows.
- Verify on a physical iPhone (see `docs/KEYBOARD_SETUP.md`) across Notes, messaging apps, password fields, Full Access OFF, and target games after macOS builds.

## Common Mistakes to Avoid
- Blindly calling `deleteBackward()` N times on Replace without checking buffer/context synchronization.
- Allowing duplicate translation requests when the user taps Translate repeatedly.
- Blocking normal typing when offline or when Full Access is disabled.
- Using `UIApplication.shared` (forbidden in extensions) or leaking repeat timers in `KeyButton`.
