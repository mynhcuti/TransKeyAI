---
name: ios-networking
description: >-
  Guides iOS URLSession async/await networking, request cancellation, timeouts,
  error mapping, and Full Access / reachability gating for TransKey AI. Activate
  when modifying ios/Shared/Networking, NetworkReachabilityMonitor, or network
  call flows in the keyboard extension or main app.
---

# iOS Networking (TransKey AI)

## Activation Scope
Use when designing, modifying, or debugging `TranslationAPIClient`, `MockTranslationClient`, `TranslationModels`, `NetworkReachabilityMonitor`, or any `URLSession` code in `ios/Shared/Networking/`, `ios/TransKeyKeyboard/`, or `ios/TransKeyAI/`.

## Role & Responsibilities
- Provide a clean, cancellable, timeout-bounded `async/await` HTTP client for `POST /v1/translate`.
- Map every network, HTTP status, rate-limit, offline, and decode failure into clear, user-actionable `TranslationClientError` cases.
- Enforce Keyboard Extension networking constraints (Full Access gate, low overhead, zero embedded secrets).

## Technical Guidelines
- **Client Abstraction**: Always program against `TranslationClientProtocol` so `MockTranslationClient` and `TranslationAPIClient` are interchangeable in UI and unit tests.
- **Request Construction**:
  - Encode `TranslationRequest` with exact wire keys (`text`, `source_language`, `target_language`, `tone`).
  - Validate trimmed non-empty input and `AppGroupConfig.maxTranslationCharacters` client-side before opening a network connection.
  - Set explicit `timeoutInterval` (`AppGroupConfig.requestTimeoutSeconds`, default 15s) and JSON headers (`Content-Type`, `Accept`).
- **Cancellation & Deduplication**:
  - Store the active `Task` in `KeyboardViewController`; ignore taps while `.translating` is active, and cancel the task on Cancel, Edit, Return, secure-field switch, or `viewWillDisappear`.
  - Check `Task.isCancelled` before updating UI state on `@MainActor`.
- **Error Mapping**:
  - `URLError.notConnectedToInternet` / `.networkConnectionLost` / `.dataNotAllowed` → `.offline`
  - `URLError.timedOut` → `.timedOut`
  - `URLError.cancelled` / `CancellationError` → `.cancelled`
  - HTTP `429` → `.rateLimited(retryAfterSeconds:)` reading `Retry-After`
  - Non-2xx → decode `TranslationAPIErrorEnvelope` into `.serverError(statusCode:message:)`
- **Full Access & Reachability**: Gate live calls behind `hasFullAccess` (in the extension) and `NWPathMonitor` reachability, always preserving original user text on failure.

## Project Constraints
- Never embed third-party AI API keys or send requests directly from iOS to Gemini/OpenAI; always call the TransKey AI backend.
- Use HTTPS in production; localhost HTTP is permitted only for local development.
- Zero third-party networking libraries (no Alamofire); use native `URLSession`.

## Practical Workflow
1. Confirm request/response wire schema matches `docs/API_DOCUMENTATION.md` and `backend/src/types/translation.ts`.
2. Inject `URLSession` into `TranslationAPIClient` so unit tests can intercept traffic via `URLProtocol`.
3. Ensure UI updates hop explicitly to `@MainActor` and never discard original text on error.

## Validation Requirements
- Cover new status codes, decoding paths, and error mappings in `ios/Tests/TransKeyCoreTests/TranslationAPIClientTests.swift`.
- Run `node scripts/validate-swift-layout.mjs` locally; run `swift test` on macOS CI.

## Common Mistakes to Avoid
- Forgetting to cancel in-flight translation tasks when the keyboard dismisses (`viewWillDisappear`).
- Swallowing HTTP 429 or server error envelopes into generic opaque messages.
- Firing a network request from `TransKeyKeyboard` without checking `hasFullAccess`.
- Hardcoding a development IP address as the production default URL.
