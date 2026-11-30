# AGENTS.md — TransKey AI Engineering Rules & Skill Guide

This file defines project-wide engineering rules and how Antigravity selects and uses the specialized skills in `.agents/skills/` for **TransKey AI** (Native iOS Vietnamese-to-Chinese AI Translation Keyboard).

---

## 1. Project Scope & Core Principle

**Type Vietnamese. Translate into Chinese. Insert directly into the conversation.**

- **MVP Direction**: Strictly one-way `vi` → `zh-CN` (Simplified Chinese default) / `zh-TW` (Traditional Chinese optional).
- **Out of Scope for MVP**: Do not add automatic incoming-message translation, OCR, screen recording, floating game overlays, or reverse Chinese-to-Vietnamese translation.
- **Target Architecture**:
  - `ios/Shared` (`TransKeyCore`): Pure `Foundation` shared models, settings, `VietnameseTelexEngine`, `CompositionBuffer`, and `TranslationAPIClient`.
  - `ios/TransKeyAI`: SwiftUI companion app (iOS 16+).
  - `ios/TransKeyKeyboard`: UIKit Custom Keyboard Extension (`UIInputViewController`).
  - `backend/`: Node.js + strict TypeScript Express REST API (`POST /v1/translate`, `GET /health`).

---

## 2. How Skills Work in This Repository

Project skills live in `.agents/skills/<skill-name>/SKILL.md` and are discovered automatically by Antigravity at workspace priority.

- **Skills are reusable instruction modules, not autonomous background agents.** Antigravity discovers their `name` and `description` via progressive disclosure and reads the full `SKILL.md` when a task matches that domain.
- **Read before editing**: Before making non-trivial changes in a domain, read the matching `SKILL.md` file(s) and follow their guidelines and validation steps.
- **Delegation**: Whether work runs sequentially in one session or is delegated to subagents depends strictly on the active Antigravity environment and task needs — never assume skills execute automatically in parallel.

---

## 3. Skill Selection Matrix

| Task / Area | Primary Skill | Path |
| --- | --- | --- |
| Swift target layout, `ios/Shared`, `project.yml`, `Package.swift`, App Groups | `ios-architecture` | `.agents/skills/ios-architecture/SKILL.md` |
| Main App views, navigation, `SettingsViewModel`, onboarding, sandbox (`ios/TransKeyAI`) | `swiftui-development` | `.agents/skills/swiftui-development/SKILL.md` |
| Keyboard UI, Telex typing, `UITextDocumentProxy`, `CompositionBuffer`, Globe, Full Access | `ios-keyboard-extension` | `.agents/skills/ios-keyboard-extension/SKILL.md` |
| `URLSession`, `async/await`, timeouts, cancellation, error mapping, reachability | `ios-networking` | `.agents/skills/ios-networking/SKILL.md` |
| Express API, Zod validation, rate limiting, env config, structured logging (`backend/`) | `backend-typescript` | `.agents/skills/backend-typescript/SKILL.md` |
| VI → ZH prompts, `zh-CN`/`zh-TW`, gaming terms, tone tuning, AI provider adapters | `translation-engineering` | `.agents/skills/translation-engineering/SKILL.md` |
| Privacy audit, secret isolation, Full Access scope, secure fields, logging hygiene | `security-privacy-review` | `.agents/skills/security-privacy-review/SKILL.md` |
| Vitest/Supertest, Swift XCTest, regressions, validation scripts, device test matrix | `ios-testing` | `.agents/skills/ios-testing/SKILL.md` |
| Minimalist iOS design, keyboard ergonomics, translation panel UX, Light/Dark, a11y | `ui-ux-design` | `.agents/skills/ui-ux-design/SKILL.md` |
| GitHub Actions macOS CI, XcodeGen, signing, provisioning, IPA packaging, releases | `release-engineering` | `.agents/skills/release-engineering/SKILL.md` |

### When to Combine Multiple Skills

Combine 2–3 skills whenever a task crosses domain boundaries (read each relevant `SKILL.md` before changing code):

- **In-keyboard translation flow changes**: `ios-keyboard-extension` + `ios-networking` + `ui-ux-design` (+ `security-privacy-review` if touching Full Access or text capture).
- **New shared preference (App ↔ Keyboard)**: `ios-architecture` + `swiftui-development` + `ios-keyboard-extension`.
- **Adding/modifying an AI provider or prompt**: `backend-typescript` + `translation-engineering` + `security-privacy-review` + `ios-testing`.
- **API contract change (`/v1/translate`)**: `backend-typescript` + `ios-networking` + `ios-testing`.
- **Preparing a device build / IPA / TestFlight**: `release-engineering` + `ios-architecture` + `security-privacy-review`.

---

## 4. Project-Wide Engineering Rules

1. **Inspect before modifying**: Read existing files before editing; never delete user code without clear justification.
2. **Modular & minimal**: Keep dependencies lean, avoid speculative abstractions, and follow Swift 5.9+ and TypeScript `strict` conventions.
3. **Never ship fake production code**: Clearly label mocks (`MockTranslationClient`, `MockTranslationProvider`) as demo/test utilities.
4. **Keep docs synchronized**: Update `README.md`, `docs/API_DOCUMENTATION.md`, `docs/ARCHITECTURE.md`, or `docs/IOS_BUILD_GUIDE.md` when behavior or contracts change.
5. **Report blockers honestly**: State the affected component, exact error/limitation, and practical workaround without fabricating passing results.

---

## 5. Milestone-Based Development

Work incrementally one milestone at a time and validate each milestone before advancing:

- **M0**: Environment inspection & initial architecture/development docs.
- **M1**: Repository foundation, target manifests (`ios/project.yml`, `ios/Package.swift`), entitlements, shared core.
- **M2**: Functional Vietnamese QWERTY + Telex keyboard and safe `CompositionBuffer` / `UITextDocumentProxy` logic.
- **M3**: Translation toolbar, panel, 7 explicit states, Insert/Replace/Edit/Retry, and companion SwiftUI app.
- **M4**: Backend REST API, Zod validation, rate limiting, privacy-safe logging, and Vitest suite.
- **M5**: AI provider integration (Gemini, OpenAI-compatible) and Vietnamese-to-Chinese quality tests.
- **M6**: Remote macOS CI build workflow, signing/App Groups documentation, and IPA packaging workflow.
- **M7**: Physical iPhone installation and real host-app / game chat verification.
- **M8**: Performance, accessibility, latency, stability, and TestFlight/App Store readiness.

---

## 6. Security & Privacy Requirements (Non-Negotiable)

- **No passive keystroke capture**: Network translation occurs only when the user explicitly taps **Translate**.
- **No user text logging or storage**: Backend logs metadata only (`requestId`, status, duration, language codes, `textLength`) and persists no user text by default.
- **No client-side AI secrets**: AI provider keys live exclusively in backend environment variables and are transmitted upstream via HTTP headers.
- **Secure fields respected**: Suspend buffering and disable Translate when `isSecureTextEntry == true`.
- **Offline typing preserved**: Normal Vietnamese typing must work even with Full Access OFF or no internet connection.

---

## 7. Testing Requirements

- **Backend (run locally on Windows & CI)**: `cd backend && npm run typecheck && npm run build && npm test && npm audit --omit=dev`.
- **iOS structural check (run locally on Windows)**: `node scripts/validate-swift-layout.mjs`.
- **Skills check (run locally on Windows)**: `node scripts/validate-skills.mjs`.
- **iOS unit & build tests (run on macOS CI)**: `cd ios && swift test` and `xcodegen generate && xcodebuild test`.
- **Physical device tests**: Recorded separately in `docs/KEYBOARD_SETUP.md`; never claim Simulator tests prove game chat compatibility.
- Never silently skip failing tests or weaken assertions.

---

## 8. Windows & Remote macOS Build Constraints

- **Windows is the primary authoring and backend test environment**, not a replacement for Xcode.
- **macOS (`macos-15` GitHub Actions or cloud/physical Mac)** is required for `swift test` (when Swift is absent locally), `xcodegen`, `xcodebuild`, code signing, and `.ipa` packaging.
- **Never claim a successful iOS build or signed `.ipa`** without actual `xcodebuild` output from an Apple build environment.
- **Sideloading caveat**: Installing external `.ipa` files still requires valid signing of both `TransKeyAI` and `TransKeyKeyboard.appex` plus matching App Group entitlements.
