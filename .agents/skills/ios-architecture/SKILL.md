---
name: ios-architecture
description: >-
  Guides native iOS target boundaries, Swift module organization, App Group
  shared storage, and extension-safe architecture for TransKey AI. Activate when
  structuring Swift files, designing shared modules in ios/Shared, modifying
  ios/project.yml or ios/Package.swift, or making target/lifecycle decisions.
---

# iOS Architecture (TransKey AI)

## Activation Scope
Use when creating or refactoring Swift modules, changing target dependencies, organizing `ios/Shared`, `ios/TransKeyAI`, or `ios/TransKeyKeyboard`, or modifying `ios/project.yml` and `ios/Package.swift`.

## Role & Responsibilities
- Maintain strict separation between the Main App (`TransKeyAI`), Custom Keyboard Extension (`TransKeyKeyboard`), and shared domain core (`TransKeyCore` in `ios/Shared`).
- Enforce Apple extension safety (`APPLICATION_EXTENSION_API_ONLY = YES`) on shared and extension code.
- Keep `ios/project.yml` (XcodeGen) and `ios/Package.swift` (SwiftPM) synchronized so core logic compiles and tests identically in both.

## Technical Guidelines
- **Module Boundaries**:
  - `ios/Shared` (`TransKeyCore`): Pure `Foundation` only. Holds models, settings, `SharedSettingsStore`, `VietnameseTelexEngine`, `CompositionBuffer`, and `TranslationAPIClient`. Never import `UIKit` or `SwiftUI` here.
  - `ios/TransKeyAI`: SwiftUI companion app (onboarding, settings, setup guide, privacy, sandbox). Links `TransKeyCore` and embeds `TransKeyKeyboard.appex`.
  - `ios/TransKeyKeyboard`: UIKit custom keyboard extension (`UIInputViewController`). Links `TransKeyCore`.
- **Shared Storage**: Exchange preferences exclusively via `SharedSettingsStore` backed by `UserDefaults(suiteName: AppGroupConfig.suiteName)` with the App Group identifier resolved from `TransKeyAppGroup` in `Info.plist`.
- **Swift Concurrency & Conventions**: Use Swift 5.9+, `Sendable` value types for shared models/state, explicit access control (`public` only across `TransKeyCore` boundaries), and dependency injection via protocols (`SettingsStoring`, `TranslationClientProtocol`).
- **Lifecycle Awareness**: Main App and Keyboard Extension run in separate processes. Always reload settings from `SharedSettingsStore` on extension `viewWillAppear` rather than caching across sessions.

## Project Constraints
- Deployment target: iOS 16.0+. Zero third-party iOS pods/packages unless explicitly justified.
- Bundle ID invariant: Extension bundle ID must be `<main-app-bundle-id>.keyboard`.
- Windows authoring constraint: Do not hand-edit `.pbxproj` files; declare all targets, entitlements, and settings in `ios/project.yml`.

## Practical Workflow
1. Identify which target owns the new responsibility (`TransKeyCore`, `TransKeyAI`, or `TransKeyKeyboard`).
2. Keep business logic pure and protocol-driven inside `ios/Shared` whenever it does not require UIKit/SwiftUI.
3. Update `ios/project.yml` if adding targets, entitlements, resources, or build settings.
4. Keep `TransKeyAI/TransKeyAI.entitlements` and `TransKeyKeyboard/TransKeyKeyboard.entitlements` identical for App Groups.

## Validation Requirements
- Run `node scripts/validate-swift-layout.mjs` on Windows after any structural or Swift change.
- Verify no `UIKit`/`SwiftUI` imports exist under `ios/Shared`.
- On macOS CI, verify `swift test` (in `ios/`) and `xcodegen generate && xcodebuild test` both pass.

## Common Mistakes to Avoid
- Importing `UIKit` or referencing `UIApplication.shared` in `ios/Shared` or `TransKeyKeyboard`.
- Compiling `ios/Shared` files directly into multiple targets instead of linking `TransKeyCore` (causes duplicate symbol conflicts in tests).
- Hardcoding `group.com.transkeyai.shared` in multiple files instead of reading `AppGroupConfig.suiteName`.
- Assuming Main App in-memory state is visible to the Keyboard Extension process.
