---
name: swiftui-development
description: >-
  Guides SwiftUI implementation for the TransKey AI Main App (onboarding,
  keyboard setup guide, settings, sandbox, and privacy screens). Activate when
  building or modifying views, view models, navigation, state management, or
  accessibility under ios/TransKeyAI.
---

# SwiftUI Development (TransKey AI Main App)

## Activation Scope
Use exclusively for the companion iOS application under `ios/TransKeyAI/`. Do **not** use SwiftUI inside `ios/TransKeyKeyboard/` (the keyboard extension uses UIKit for memory and responsiveness predictability).

## Role & Responsibilities
- Build clear, native iOS 16+ SwiftUI screens for onboarding, keyboard activation instructions, language/backend settings, privacy disclosure, and the local keyboard test sandbox.
- Bind UI state cleanly to `TransKeyCore` settings persisted via `SharedSettingsStore`.
- Maintain consistent light/dark appearance, Dynamic Type scaling, and VoiceOver accessibility.

## Technical Guidelines
- **Navigation & Structure**: Use `NavigationStack` and `TabView` (iOS 16+). Keep views declarative and small; extract reusable row/section builders when views exceed ~150 lines.
- **State Management**:
  - Use `@MainActor final class ...: ObservableObject` for view models (`SettingsViewModel`).
  - Use `@StateObject` for view-owned lifecycle, `@ObservedObject` for injected models, `@State` / `@FocusState` for transient UI state.
  - Persist preference mutations immediately through `SettingsStoring` so the Keyboard Extension sees updates on next appearance.
- **System Integration**:
  - Open iOS Settings via `UIApplication.openSettingsURLString` (Main App only).
  - Refresh keyboard activation state (`KeyboardStatusChecker`) on `UIApplication.willEnterForegroundNotification`.
- **Accessibility & Appearance**:
  - Use semantic system styles (`.body`, `.subheadline`, `.footnote`, `.secondary`, `.tint`) rather than hardcoded light-only colors or fixed font sizes.
  - Provide explicit `.accessibilityLabel` on icon-only buttons and custom editors.

## Project Constraints
- Minimum target is iOS 16.0: avoid iOS 17-only APIs (`@Observable`, `ContentUnavailableView`, two-argument `onChange`) unless gated with `#available(iOS 17, *)`.
- Warn visibly when a non-localhost `http://` backend URL is entered.
- Never embed AI provider API keys or request them from end users in the Main App UI.

## Practical Workflow
1. Check `SettingsViewModel` and `TransKeySettings` before adding new user-facing preferences.
2. Implement SwiftUI views using native `Form`/`List` sections and standard iOS controls.
3. Wire async actions (such as connection testing) with `Task` and explicit loading/success/failure states.
4. Confirm both Light Mode and Dark Mode contrast using semantic colors.

## Validation Requirements
- Run `node scripts/validate-swift-layout.mjs` on Windows to verify syntax balance and manifest integrity.
- Verify no iOS 17+ APIs are used unguarded.
- Verify compilation on macOS CI (`xcodebuild build` for `TransKeyAI`).

## Common Mistakes to Avoid
- Using SwiftUI `@Observable` (iOS 17+) when the deployment target is iOS 16.0.
- Hardcoding white/black backgrounds that break Dark Mode.
- Forgetting `@MainActor` on view models that publish async network results.
- Calling `UserDefaults.standard` instead of `SharedSettingsStore` for settings needed by the keyboard.
