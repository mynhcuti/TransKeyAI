---
name: ios-testing
description: >-
  Guides automated testing and device verification for TransKey AI, including
  backend Vitest/Supertest suites, Swift XCTest core logic suites, local Windows
  structural validation, macOS CI verification, and physical iPhone test
  checklists. Activate when writing tests, fixing regressions, or verifying
  milestones.
---

# Testing & Verification (TransKey AI)

## Activation Scope
Use when authoring unit/integration tests, verifying bug fixes, checking milestone readiness, or updating test documentation across `backend/tests/`, `ios/Tests/TransKeyCoreTests/`, `scripts/validate-swift-layout.mjs`, and `docs/KEYBOARD_SETUP.md`.

## Role & Responsibilities
- Maintain high-confidence automated coverage for all critical backend and iOS core logic.
- Separate what is verified locally on Windows, what is verified on macOS CI, and what requires a physical iPhone — never conflating them.

## Technical Guidelines
- **Backend Automated Tests (`backend/tests/` — Vitest + Supertest)**:
  - Must cover: valid `vi` → `zh-CN` / `zh-TW` translation, gaming/numbers/names/long inputs, empty/whitespace text (`400`), invalid source/target language (`400`), oversized input (`400`), malformed JSON & unknown fields (`400`), provider timeout (`504`), provider failure (`502`), per-IP rate limiting (`429` + `Retry-After` + window reset), provider adapters (`GeminiProvider`, `OpenAICompatibleProvider` with mocked `fetch`), and privacy-safe logging (zero user text in logs).
- **iOS Core Logic Tests (`ios/Tests/TransKeyCoreTests/` — XCTest)**:
  - Must cover: `VietnameseTelexEngine` (diacritics, tone placement, `qu`/`gi` glides, double-key undo for gaming terms, `z` removal, uppercase), `CompositionBuffer` (deltas, backspace, reconciliation on host clear/cursor move, safe vs unsafe Replace, secure-entry suspension, post-commit reset), `TranslationModels` (wire `snake_case` JSON, URL validation, 7 states), `TranslationAPIClient` (`URLProtocol` stubs for 200/429/500/offline/timeout/empty), and `SharedSettingsStore` (isolated `UserDefaults` suite).
- **Windows Local Structural Validation**:
  - Run `node scripts/validate-swift-layout.mjs` to validate required manifests, XML plist/entitlements balance, App Group alignment, Foundation-only `TransKeyCore`, secret absence, and Swift lexical delimiter balance.
- **Physical iPhone Testing (Milestone 7)**:
  - Track manual device checks in `docs/KEYBOARD_SETUP.md` (normal typing, Globe switching, translation, Insert/Replace/Edit/Retry, offline, Full Access OFF, password fields, messaging apps, and supported game chats).

## Project Constraints
- Never silently skip failing tests or weaken assertions to achieve green builds.
- Never claim iOS compilation or `XCTest` passed without actual macOS command output.
- Never claim Simulator testing proves compatibility with third-party iOS games.

## Practical Workflow
1. For any bug fix or new rule, add a failing regression test first (Vitest for backend; XCTest for `TransKeyCore`).
2. Implement the minimal fix.
3. Run all executable local checks (`npm run typecheck`, `npm run build`, `npm test`, `node scripts/validate-swift-layout.mjs`) and inspect exact output.
4. Note clearly which checks remain pending for macOS CI (`swift test`, `xcodebuild test`) or physical iPhone verification.

## Validation Requirements
- Report exact commands run and exact pass/fail counts.
- Any test gap caused by Windows platform limits must be reported explicitly as "pending macOS CI" or "pending physical iPhone".

## Common Mistakes to Avoid
- Writing tests that depend on live internet or real AI API keys in CI.
- Sharing `UserDefaults.standard` between tests instead of unique temporary suite names.
- Reporting `validate-swift-layout.mjs` as equivalent to `xcodebuild` compilation.
- Skipping regression tests when tweaking Telex rules or `CompositionBuffer` edge cases.
