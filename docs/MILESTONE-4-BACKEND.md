# Milestone 4 — TransKey AI Backend REST API

This document summarizes the Milestone 4 backend implementation in `backend/` and its compatibility with the native iOS **TransKey AI** client (`TransKeyCore` / `TranslationAPIClient`).

---

## 1. Architecture Decisions

- **HTTP Framework**: **Fastify 5** with strict TypeScript (`strict`, `noUncheckedIndexedAccess`, `noImplicitReturns`, `noUnusedLocals`, `noUnusedParameters`) and ESM (`NodeNext`).
- **Validation**: **Zod** strict schema validation rejecting null, missing, empty, oversized, unknown fields (including client-supplied provider names), and unsupported language pairs without silent truncation.
- **No Database / No Persistence**: Translation requests and results are processed purely in memory and never stored.
- **Provider Abstraction**: `TranslationProvider` interface decouples HTTP/service layers from any specific AI SDK.
  - `MockTranslationProvider`: Explicit development/test fixture (`name = "mock"`, `isMock = true`). Disallowed at startup when `NODE_ENV=production`.
  - `UnavailableTranslationProvider`: Fail-closed provider (`TRANSLATION_PROVIDER=none`) returning HTTP `503 TRANSLATION_SERVICE_UNAVAILABLE` rather than faking production translations.
  - Real AI providers (Gemini / OpenAI-compatible) are intentionally out of scope for Milestone 4 and plug behind `TranslationProvider` in Milestone 5.

---

## 2. API Contract & iOS Compatibility

The backend aligns 1:1 with `ios/Shared/Networking/TranslationAPIClient.swift` and `ios/Shared/Models/TranslationModels.swift`:

- `GET /health` and `GET /v1/health`: Liveness probe returning `status`, `service`, `version`, `translation_available`, `provider_mode`, `timestamp`.
- `POST /v1/translate`:
  - Request wire keys: `text`, `source_language` (`"vi"`), `target_language` (`"zh-CN"` default, `"zh-TW"` supported), `tone` (`"natural"` | `"casual"` | `"polite"` | `"gaming"`).
  - Success response: `{ success: true, translated_text, source_language, target_language, request_id, provider, is_mock }`.
  - Error response (uniform across all endpoints & errors): `{ success: false, request_id, error: { code, message } }`.
- Coordinated additive update in `ios/Shared/Models/TranslationModels.swift`: added optional `requestId`, `provider`, and `isMock` decoding properties (with `nil` defaults) so existing and Milestone 4 payloads decode cleanly.

Full OpenAPI 3.1 specification: [backend/docs/openapi.yaml](../backend/docs/openapi.yaml).

---

## 3. Security, Privacy, Auth & Rate Limiting

- **Environment Validation (`backend/src/config/env.ts`)**: Fails fast on boot for invalid values, `TRANSLATION_PROVIDER=mock` in production, `AUTH_MODE=disabled` in production, or `BACKEND_API_SECRET < 32` chars in `bearer` mode.
- **Authentication Boundary (`backend/src/plugins/auth.ts`)**: Swappable `RequestAuthenticator` interface with `DisabledAuthenticator` (dev/test only) and `BearerTokenAuthenticator` (constant-time SHA-256 `crypto.timingSafeEqual`).
  - *Honest limitation*: Static secrets embedded inside a public iOS binary are not confidential. Public mobile production deployments will require Apple App Attest or short-lived signed session tokens / user auth.
- **Rate Limiting (`backend/src/plugins/rate-limit.ts`)**: Configurable `InMemoryFixedWindowRateLimiter` with `X-RateLimit-*` and `Retry-After` headers. Ignores `X-Forwarded-For` unless `TRUST_PROXY=true`.
  - *Honest limitation*: In-memory buckets are single-instance only; horizontal scaling requires Redis or a shared distributed store.
- **HTTP Hardening (`backend/src/plugins/security.ts`)**: `X-Content-Type-Options: nosniff`, `X-Frame-Options: DENY`, `Referrer-Policy: no-referrer`, `Permissions-Policy`, `Content-Security-Policy: default-src 'none'`, `Cache-Control: no-store`, `Strict-Transport-Security` in production, no permissive CORS, `32 KiB` body limit (`413 PAYLOAD_TOO_LARGE`).
- **Privacy-Safe Logging (`backend/src/utils/logger.ts` + `request-context.ts`)**: Disables Fastify raw request logging, logs only allowlisted metadata (`requestId`, `method`, `route`, `statusCode`, `durationMs`, `provider`, `sourceLanguage`, `targetLanguage`, `textLength`, `errorCode`), and recursively redacts sensitive keys (`text`, `sourceText`, `translated_text`, `authorization`, `apiKey`, `secret`, `token`, `password`).

---

## 4. Windows Local Developer Commands (PowerShell)

```powershell
cd backend
Copy-Item .env.example .env
npm ci
npm run lint
npm run typecheck
npm run test:unit
npm run test:integration
npm run build
npm audit --omit=dev
npm run dev
```

---

## 5. Remaining Work Before Milestone 5
1. Push Milestone 4 changes to GitHub so `.github/workflows/backend-ci.yml` and `.github/workflows/ios-build.yml` both run cleanly on GitHub Actions.
2. Design and integrate production AI provider adapters (Gemini / OpenAI-compatible) behind `TranslationProvider` in Milestone 5 with prompt engineering, output sanitization, and live quality evaluations.
3. Plan mobile client attestation / session auth (Apple App Attest or user token exchange) and Redis-backed rate limiting before any public production deployment.
