# Milestone 3 — TransKey AI Translation Keyboard UI/UX

This document summarizes the Milestone 3 implementation of the dedicated in-keyboard Vietnamese-to-Chinese translation experience for **TransKey AI** (`TransKeyKeyboard` + `TransKeyCore`).

---

## 1. Implemented Functionality

### A. Keyboard Mode Switching (`Normal` ↔ `Translation`)
TransKey AI supports two integrated keyboard modes sharing the **single** `KeyboardRowsView` implementation (zero duplicate keyboards):

1. **Normal Vietnamese Keyboard Mode** (`KeyboardMode.normal`):
   - Compact top `TranslationToolbarView` (`44pt` portrait / `36pt` landscape) with:
     - **Translation Mode toggle** (`character.bubble`) to open the translation workspace directly.
     - **`VI → ZH (简/繁)`** target language toggle (defaults to `zh-CN` Simplified Chinese).
     - **`Telex` / `ABC`** Vietnamese input toggle.
     - Live composing text preview.
     - Explicit **`Translate`** button (disabled when input is empty, in secure fields, or while translating).
   - Full 4-row QWERTY keyboard (`KeyboardRowsView`) preserving Vietnamese Telex, Shift/Caps Lock, hold-to-repeat Backspace, Space, Return, `123`, `#+=`, Globe keyboard switching, and Light/Dark themes.

2. **Translation Mode** (`KeyboardMode.translation`):
   - Compact header (`34pt` portrait / `30pt` landscape): **TransKey AI** branding, `Translate` mode pill, explicit `Mock` badge whenever the offline development mock is active, `VI → ZH (简/繁)` toggle, `Telex` toggle, and a `Keyboard` collapse button (`keyboard.chevron.compact.down`) to return to Normal mode.
   - **Vietnamese Input Pane**: scrollable multiline display showing the current composing text while the user continues typing Vietnamese with Telex on the keyboard below, paired with an explicit `Translate` CTA (with inline progress spinner and duplicate-tap lock).
   - **Chinese Result Pane**: scrollable, selectable multiline output showing empty, loading, stale (dimmed), translated, failed, or unavailable states.
   - **Contextual Result Actions**: `Insert`, `Replace`, `Retry`, and `Clear`.
   - **Adaptive Orientation Layout**:
     - **Portrait (`verticalSizeClass == .regular`)**: Input pane stacked above Result pane (`KeyboardRowsView` adapts to `192pt`).
     - **Landscape (`verticalSizeClass == .compact`)**: Input pane and Result pane rendered **side-by-side** (`50%` / `50%`) with compact `146pt` keyboard rows so host chat fields remain visible in landscape games.

---

## 2. Explicit Translation State Flow

Managed by the pure-Foundation `TranslationSessionStateMachine` (`ios/Shared/Input/TranslationSessionStateMachine.swift`) and `TranslationState` (`ios/Shared/Models/TranslationState.swift`):

| State | Behavior | Translate | Insert | Replace | Retry |
| --- | --- | --- | --- | --- | --- |
| `idle` | Empty input & result; normal typing active | Disabled | Disabled | Disabled | Hidden |
| `editing(sourceText, staleTranslation)` | Live Vietnamese input updated; if user modifies input or toggles `zh-CN`/`zh-TW` after a translation, previous Chinese text is dimmed with an outdated warning banner | Enabled | Disabled | Disabled | Hidden |
| `translating(sourceText)` | Compact progress indicator; input preserved; duplicate requests ignored; late responses invalidated if user edits input mid-flight | Disabled | Disabled | Disabled | Hidden |
| `translated(snapshot)` | Selectable multiline Chinese result displayed; `Mock Preview` labeled when using mock | Enabled | Enabled until inserted (`"Inserted"` prevents duplicates) | Enabled **only** when `TextDocumentSession.replacementPlan` is `.safe` | Visible |
| `translationFailed(sourceText, message)` | Concise error banner; Vietnamese source text preserved | Enabled | Disabled | Disabled | Visible |
| `unavailable(sourceText, reason)` | Actionable explanation (`.serviceNotConfigured`, `.fullAccessRequired`, `.offline`, `.secureTextEntry`); offline Vietnamese typing remains functional | Disabled on secure fields | Disabled | Disabled | Visible (except secure fields) |

---

## 3. Safe Insert & Replace Behavior

Implemented in Foundation-only `TextDocumentSession` (`ios/Shared/Input/TextDocumentEditingProxy.swift`) and bridged to UIKit via `TextDocumentCoordinator`:

### Insert
- Inserts trimmed translated Chinese text directly at the current cursor position via `UITextDocumentProxy.insertText(_:)`.
- Adds a single leading space only when `documentContextBeforeInput` is non-nil and ends with a non-whitespace character; never double-spaces after whitespace/newlines or when context is `nil`.
- Preserves all surrounding text before and after the cursor; deletes zero characters.
- No-ops safely on empty/whitespace results.
- `TranslationSessionStateMachine.markInserted()` transitions Insert to `"Inserted"` (disabled) to prevent accidental duplicate insertion.

### Replace
- Evaluates `TextDocumentSession.replacementPlan(for:)` against `CompositionBuffer` and `documentContextBeforeInput` **both** when rendering button enablement and again at tap time.
- Deletes **only** the exact verified character count of TransKey AI's own tracked Vietnamese composition when `documentContextBeforeInput` matches the tracked suffix, preserving any text before the composition and after the cursor.
- **Refuses deletion (`.cannotReplace`, 0 characters deleted)** and disables the Replace button whenever:
  - The cursor moved externally (e.g., user tapped into the middle of the sentence).
  - The host app mutated the text field externally.
  - The text was typed before switching into TransKey AI (untracked composition).
  - Host text context is unavailable (`documentContextBeforeInput == nil`, enforced by `requireVerifiedContextForReplace = true`).
  - The field is a secure password field (`isSecureTextEntry == true`).
  - The translated text is empty.

### Clear
- Cancels any active translation task and clears only TransKey AI's local composition buffer and translation workspace (`idle`) **without** deleting text in the host application.

---

## 4. Mock Translation Boundary & Privacy Guarantees

- **No production backend/AI calls in Milestone 3**: By default, `TransKeySettings.backendBaseURL` points to the placeholder `https://api.transkeyai.example.com`. `TransKeySettings.isConfiguredBackendEndpoint` explicitly rejects placeholder `example.com` hosts so tapping Translate in default live mode cleanly enters `.unavailable(.serviceNotConfigured)` instead of making external network requests.
- **Development Mock (`MockTranslationClient`)**: Clearly marked with `isDevelopmentMock = true` and a visible `Mock` / `Mock Preview` UI indicator. Provides deterministic offline Vietnamese → Simplified/Traditional Chinese translations (including multiline phrases) plus configurable error injection for unit tests. Never impersonates production AI output.
- **Privacy & Security**:
  - Zero automatic translation while typing; translation runs exclusively on explicit user tap.
  - Zero logging or persistence of typed Vietnamese text or translated Chinese output.
  - Secure text fields (`isSecureTextEntry == true`) immediately suspend buffering, cancel active tasks, and disable translation.
  - Offline Vietnamese typing works even with Full Access OFF and no network connection.

---

## 5. Known iOS Keyboard Extension Limitations

1. **Restricted `UITextDocumentProxy` context**: Apple does not guarantee access to the full host document; some apps and custom game engines return `nil` or truncated windows for `documentContextBeforeInput`. When context is unavailable, Replace is intentionally disabled and the user is guided to use Insert safely.
2. **Host-controlled third-party keyboard eligibility**: Individual iOS apps, games, and secure password fields may disallow third-party keyboards at the OS level.
3. **Keyboard extension memory ceiling**: iOS enforces strict memory limits (~48–60 MB) on keyboard extensions; all Milestone 3 views use lightweight UIKit controls, SF Symbols, and dynamic colors with zero SwiftUI hosting overhead in the extension.

---

## 6. Remaining Validation Requirements

- **macOS CI (`macos-15`)**: Must run `swift test --verbose`, `xcodegen generate`, `xcodebuild test` on iOS Simulator, and post-build `Info.plist` / embedded `.appex` verification for all Milestone 3 changes.
- **Physical iPhone (Milestone 7)**: Real-device verification is still required for visual polish in Light/Dark mode, portrait/landscape game chat heights, touch target ergonomics, Globe switching, Full Access OFF/ON, and real host app/game compatibility.
