---
name: backend-typescript
description: >-
  Guides Node.js and strict TypeScript backend development for TransKey AI
  (Express REST API, Zod validation, environment configuration, AI provider
  abstraction, rate limiting, and privacy-safe structured logging). Activate
  when modifying files under backend/.
---

# Backend TypeScript (TransKey AI)

## Activation Scope
Use for all work inside `backend/` including routes, controllers, services, provider adapters, middleware, environment config, and server packaging.

## Role & Responsibilities
- Maintain a minimal, reliable, TypeScript-strict Express REST backend (`POST /v1/translate`, `GET /health`) that shields AI provider credentials from the iOS client.
- Enforce strict request validation, timeout control, per-IP rate limiting, and consistent JSON error envelopes.
- Keep structured logs strictly free of user text and translated output.

## Technical Guidelines
- **TypeScript Strictness**: Keep `strict: true`, `noUncheckedIndexedAccess: true`, `noImplicitReturns: true`, and ESM `.js` relative import specifiers (`moduleResolution: NodeNext`). Avoid `any`.
- **API Contract**:
  - `POST /v1/translate` accepts `{ text, source_language: "vi", target_language: "zh-CN" | "zh-TW", tone?: "natural" | "casual" | "polite" | "gaming" }` with `.strict()` Zod validation (reject unknown fields, empty/whitespace text, and oversized payloads).
  - Success response: `{ success: true, translated_text, source_language, target_language }`.
  - Error response: `{ success: false, error: { code, message } }`.
- **Provider Abstraction**: All AI backends implement `TranslationProvider` (`translate(input, signal)`). Use native `fetch` + `AbortController` timeouts rather than heavy provider SDKs unless strongly justified.
- **Configuration**: Load and validate all env vars in `backend/src/config/env.ts` via Zod; fail fast on boot if `TRANSLATION_PROVIDER=gemini|openai` is missing its required API key. Update `backend/.env.example` whenever adding config keys.
- **Privacy-Safe Logging**: `requestLogger.ts` may record only `requestId`, `method`, `path`, `statusCode`, `durationMs`, `provider`, `sourceLanguage`, `targetLanguage`, `textLength`, and `errorCode`. Never log request or response bodies.
- **Dependency Hygiene**: Keep production dependencies minimal (`express`, `helmet`, `zod`, `dotenv`) and audit with `npm audit --omit=dev`.

## Project Constraints
- Runs natively on Windows, Linux, and macOS with Node.js.
- Do not add a database or persist user translation text by default.
- Never hardcode provider API keys in source or tests.

## Practical Workflow
1. Define or update Zod schemas and types in `backend/src/types/translation.ts`.
2. Implement business logic in `services/` or `providers/` behind `createApp(options)` dependency injection so routes remain thin and unit-testable.
3. Update `docs/API_DOCUMENTATION.md` if any endpoint, status code, or env variable changes.
4. Run full typecheck, build, test, and audit commands before completing the task.

## Validation Requirements
- From `backend/`, all of the following must exit `0`:
  - `npm run typecheck`
  - `npm run build`
  - `npm test`
  - `npm audit --omit=dev` (0 high/critical production vulnerabilities)

## Common Mistakes to Avoid
- Logging `req.body`, raw provider payloads, or translated strings in error or info logs.
- Putting API keys in URL query strings (always pass via HTTP headers like `x-goog-api-key` or `Authorization: Bearer`).
- Missing `clearTimeout` in `finally` blocks around `AbortController` timeouts.
- Leaving `docs/API_DOCUMENTATION.md` or `.env.example` out of sync with `env.ts`.
