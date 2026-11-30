# TransKey AI — System Architecture

## 1. High-Level Overview

```text
┌──────────────────────────────────────────────────────────┐
│                TransKey AI Main App (SwiftUI)            │
│  Onboarding · Settings · Setup Guide · Privacy · Sandbox │
└───────────────────────────┬──────────────────────────────┘
                            │ UserDefaults(suiteName: group.com.transkeyai.shared)
                            ▼
┌──────────────────────────────────────────────────────────┐
│                 App Group Shared Storage                 │
│  Target Script (zh-CN / zh-TW) · Tone · Telex · API URL  │
└───────────────────────────┬──────────────────────────────┘
                            │ Read-only / Shared Preferences
                            ▼
┌──────────────────────────────────────────────────────────┐
│        TransKey AI Keyboard Extension (UIKit)            │
│  KeyboardViewController (UIInputViewController)          │
│   ├── KeyboardRowsView (QWERTY / 123 / #+= / Globe)      │
│   ├── VietnameseTelexEngine (real-time VI diacritics)    │
│   ├── CompositionBuffer + TextDocumentCoordinator        │
│   ├── TranslationToolbarView (VI → ZH | Translate)       │
│   ├── TranslationPanelView (Insert/Replace/Edit/Retry)   │
│   └── TranslationAPIClient (URLSession + cancellation)   │
└───────────────────────────┬──────────────────────────────┘
                            │ HTTPS POST /v1/translate (only when user taps Translate)
                            ▼
┌──────────────────────────────────────────────────────────┐
│         TransKey AI Backend (Node.js / TypeScript)       │
│  Helmet · CORS · Privacy-Safe Logger · Rate Limiter      │
│   ├── Zod Input Validation                               │
│   ├── TranslationService (timeout, normalization)        │
│   └── TranslationProvider Interface                      │
│        ├── GeminiProvider                                │
│        ├── OpenAICompatibleProvider                      │
│        └── MockTranslationProvider                       │
└───────────────────────────┬──────────────────────────────┘
                            │ HTTPS (server-side secret API key)
                            ▼
┌──────────────────────────────────────────────────────────┐
│                   AI Translation Model                   │
└──────────────────────────────────────────────────────────┘
```

---

## 2. iOS Target Architecture

### Target 1: `TransKeyAI` (Main iOS App)
- **Bundle ID**: `com.transkeyai.app` (configurable via XcodeGen variables)
- **UI Framework**: SwiftUI (iOS 16+)
- **Entitlements**: `com.apple.security.application-groups` → `group.com.transkeyai.shared`
- **Responsibilities**:
  - First-launch onboarding explaining how to enable the keyboard in iOS Settings and why Full Access is needed for online translation.
  - Shared preferences management (`SharedSettingsStore`) persisted to the App Group container.
  - Built-in sandbox text field so users can test typing and translation immediately without leaving the app.
  - Privacy explanation and keyboard activation status detection.

### Target 2: `TransKeyKeyboard` (Custom Keyboard Extension)
- **Bundle ID**: `com.transkeyai.app.keyboard` (strictly prefixed by the host app bundle ID as required by Apple)
- **UI Framework**: UIKit (`UIInputViewController`) + Auto Layout
- **Info.plist `NSExtensionAttributes`**:
  - `PrimaryLanguage`: `vi`
  - `RequestsOpenAccess`: `true` (requested so the user *may* enable Full Access for HTTPS requests; typing still works if Full Access is OFF)
  - `IsASCIICapable`: `true`
- **Entitlements**: `com.apple.security.application-groups` → `group.com.transkeyai.shared`
- **Memory Discipline**: iOS enforces a strict memory ceiling (~48–60 MB) on keyboard extensions. Therefore `TransKeyKeyboard` uses lightweight UIKit views, zero third-party SDK dependencies, no image assets in key caps, and cancels in-flight network requests on teardown or re-trigger.

### Shared Core (`ios/Shared` / SwiftPM `TransKeyCore`)
Shared across both targets and independently unit-testable via `TransKeyCoreTests`:
- `AppGroupConfig` & `TransKeySettings` & `SharedSettingsStore`
- `Language`, `TranslationTone`, `TranslationRequest`, `TranslationResponse`, `TranslationError`, `TranslationState`
- `VietnameseTelexEngine` — pure, deterministic state machine for Vietnamese Telex composition
- `CompositionBuffer` — tracks user-authored text for the active turn without assuming full access to host document history
- `TranslationAPIClient` & `MockTranslationClient` conforming to `TranslationClientProtocol`

---

## 3. Text Input, Buffering & Safe Replacement Design

Because `UITextDocumentProxy` only exposes a partial window around the cursor (`documentContextBeforeInput` / `documentContextAfterInput`) and some apps (especially custom game engines) return `nil` or inconsistent context:

1. **Internal Composition Buffer (`CompositionBuffer`)**:
   - Records text typed through TransKey AI in the current turn (`pendingText`).
   - Tracks the active Vietnamese word being composed by `VietnameseTelexEngine` so diacritic transformations delete only the current word's character delta and insert the transformed word.
   - Resets cleanly on `Return`/send or after an `Insert`/`Replace` commit so previously translated text is never translated twice.
2. **Host Context Reconciliation**:
   - On `textDidChange`, the coordinator compares `documentContextBeforeInput` against the tail of `CompositionBuffer`.
   - If the host field becomes completely empty (e.g., user pressed Send in game chat), the buffer resets automatically.
3. **Safe `Replace` Semantics**:
   - Before deleting backward to replace original Vietnamese text with Chinese, `TextDocumentCoordinator` verifies that:
     - The buffer has a known character count `N > 0`, AND
     - Either `documentContextBeforeInput` ends with the exact tracked suffix, OR (when the host returns `nil` context) we only delete the exact count typed in the unbroken turn since the last known cursor sync.
   - If an external cursor move or host mutation broke synchronization, TransKey AI refuses to blindly delete unknown host text and falls back safely (informing the user to use **Insert** or manually clear the field).
4. **Secure Text Entry (`isSecureTextEntry == true`)**:
   - When the host field is a password/PIN field, the translation toolbar and buffer are immediately suspended and cleared; keystrokes pass directly to `UITextDocumentProxy` with zero buffering.

---

## 4. Translation State Machine

The keyboard UI renders one explicit `TranslationState` at a time:

| State | Trigger | UI Behavior |
| --- | --- | --- |
| `idle` | Initial / after Insert, Replace, or Edit | Compact toolbar (`VI → ZH` + `Translate`) |
| `translating(original)` | User taps Translate | Spinner + Cancel button; duplicate taps ignored; previous task cancelled |
| `success(original, translated)` | Backend returns HTTP 200 valid payload | Expanded panel showing Original + Translation + `Insert`, `Replace`, `Edit`, `Retry` |
| `failed(original, message)` | HTTP 4xx/5xx, timeout, or decode failure | Error banner preserving Original text + `Retry` and `Edit` |
| `offline(original)` | `NWPathMonitor` reports unsatisfied path or `URLError.notConnectedToInternet` | Clear offline banner preserving Original text + `Retry` |
| `emptyInput` | User taps Translate with empty/whitespace buffer | Brief non-intrusive hint ("Type Vietnamese text first") |
| `fullAccessUnavailable` | `UIInputViewController.hasFullAccess == false` and mock mode is OFF | Clear explanation of why Full Access is required for online translation; typing remains unaffected |

---

## 5. Backend Architecture & Privacy Guarantees

- **Strict Secret Isolation**: AI provider keys (`GEMINI_API_KEY`, `OPENAI_API_KEY`) exist exclusively in backend environment variables. The iOS app and keyboard never embed or transmit AI provider keys.
- **Zero-Persistence Default**: The backend holds no database and never writes user text to disk.
- **Privacy-Safe Logging**: Structured JSON logs record only metadata (`requestId`, `statusCode`, `durationMs`, `source_language`, `target_language`, `textLength`, `provider`). Request/response bodies are never logged.
- **Provider Abstraction**: `TranslationProvider` exposes `translate(request: ProviderTranslationRequest, signal: AbortSignal): Promise<string>`. Switching providers requires only changing `TRANSLATION_PROVIDER` in `.env`.
- **Resilience**: Strict Zod schema validation, max text length (`1000` chars), configurable per-request timeout (`AbortController`), and per-IP rate limiting.
