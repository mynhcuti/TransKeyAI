---
name: security-privacy-review
description: >-
  Audits TransKey AI for keyboard privacy, API key isolation, Full Access scope,
  secure text entry handling, data minimization, HTTPS enforcement, privacy-safe
  logging, and backend hardening. Activate before shipping changes that touch
  networking, input handling, logging, configuration, or credentials.
---

# Security & Privacy Review (TransKey AI)

## Activation Scope
Use when reviewing or modifying keyboard text capture/buffering, Full Access handling, backend endpoints, middleware, logging, provider credentials, environment config, or privacy disclosures (`PrivacyView.swift`, `docs/PRIVACY.md`).

## Role & Responsibilities
- Enforce TransKey AI's privacy-first architecture across both the iOS client and Node.js backend.
- Identify credential leaks, passive keystroke capture risks, unintended data persistence, and insecure transport/configuration before code merges.
- Ensure privacy documentation makes honest, verifiable claims (never overpromising "100% private").

## Technical Guidelines
- **Keyboard Privacy Invariants**:
  - Zero passive keystroke streaming or background telemetry. Network requests fire **only** on explicit Translate tap.
  - When `textDocumentProxy.isSecureTextEntry == true`, immediately clear/suspend `CompositionBuffer` and disable Translate.
  - Normal Vietnamese typing must continue working when Full Access is disabled or network is unavailable.
- **Secret Isolation**:
  - AI provider keys (`GEMINI_API_KEY`, `OPENAI_API_KEY`) must exist **only** in backend environment variables — never in Swift sources, `.plist`, `.entitlements`, git history, or `.env.example`.
  - Pass upstream keys via HTTP headers (`x-goog-api-key`, `Authorization: Bearer`), never query parameters.
- **Data Minimization & Logging**:
  - Backend must not persist original or translated text to disk or any database by default.
  - Structured logs must never emit user text, translated output, or auth headers (verified by automated test in `backend/tests/translate.api.test.ts`).
- **Transport & Backend Hardening**:
  - Enforce HTTPS in production (`TransKeySettings.isUsingInsecureNonLocalURL` warns on non-localhost HTTP).
  - Keep `helmet()`, JSON body size cap (`32kb`), Zod `.strict()` schema validation, `MAX_TEXT_LENGTH` bounds, per-IP rate limiting, and non-leaking error responses (no stack traces in HTTP output).

## Project Constraints
- Keep `PrivacyView.swift` and `docs/PRIVACY.md` accurate whenever backend providers, logging fields, or Full Access behavior change.
- Explicitly disclose that live translation forwards user-selected text from the backend to the configured upstream AI provider over HTTPS.

## Practical Workflow
1. Scan `ios/` and `backend/src/` for hardcoded credentials, raw text logging, or unguarded network triggers.
2. Verify secure text entry handling and Full Access gating in `KeyboardViewController.swift`.
3. Verify backend validation, body limits, rate limits, error sanitization, and `npm audit --omit=dev`.
4. Confirm `docs/PRIVACY.md` and `PrivacyView.swift` match actual runtime behavior.

## Validation Requirements
- `node scripts/validate-swift-layout.mjs` reports zero suspected hardcoded API keys in `ios/`.
- `cd backend && npm test` passes the privacy log assertion test (`never logs original user text or translated output`).
- `cd backend && npm audit --omit=dev` reports zero high/critical production vulnerabilities.

## Common Mistakes to Avoid
- Adding `console.log(req.body)` or debug logging of translations and leaving it in production paths.
- Treating `RequestsOpenAccess = true` as permission to send keystrokes without explicit user action.
- Claiming "zero third-party data sharing" when live mode calls Gemini or OpenAI through the backend.
- Committing `.env`, `.p12`, `.mobileprovision`, or `.key` files to Git.
