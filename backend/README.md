# TransKey AI — Backend REST API

Privacy-first **Fastify + strict TypeScript + Zod** REST API for the native iOS **TransKey AI** Vietnamese-to-Chinese custom keyboard.

> **Milestone 4 Status**: Implements the full REST API architecture, strict input validation, configurable authentication boundary, fixed-window rate limiting, privacy-safe structured logging with redaction, deterministic `MockTranslationProvider`, fail-closed `UnavailableTranslationProvider`, OpenAPI 3.1 spec, Dockerfile, and Vitest unit/integration suites. Real AI provider integration (Gemini / OpenAI-compatible) is scheduled for **Milestone 5**.

---

## Requirements

- **Node.js**: `>= 20.0.0` LTS (tested on Node 22 LTS / Node 26)
- **npm**: bundled with Node.js

---

## Local Setup on Windows (PowerShell)

```powershell
cd backend
Copy-Item .env.example .env
npm ci
npm run dev
```

By default, `.env.example` configures `TRANSLATION_PROVIDER=mock` and `AUTH_MODE=disabled` for explicit local development without external API keys.

---

## NPM Scripts

```powershell
npm run dev               # Start watch-mode dev server (tsx watch src/server.ts)
npm run lint              # ESLint strict rules (no console, no unused vars, strict TS)
npm run typecheck         # TypeScript strict type checking (tsc --noEmit)
npm run test              # Run all unit + integration Vitest suites
npm run test:unit         # Run unit tests only (tests/unit/)
npm run test:integration  # Run Fastify integration tests only (tests/integration/)
npm run build             # Compile TypeScript to dist/
npm run start             # Run compiled production bundle (node dist/server.js)
```

---

## API Endpoints

Full OpenAPI 3.1 contract: [docs/openapi.yaml](./docs/openapi.yaml)

| Method | Path | Auth | Description |
| --- | --- | --- | --- |
| `GET` | `/health` | Public | Liveness check (`status`, `version`, `translation_available`, `provider_mode`) |
| `GET` | `/v1/health` | Public | Versioned liveness check |
| `POST` | `/v1/translate` | Enforced when `AUTH_MODE=bearer` | One-way `vi` → `zh-CN` (default) / `zh-TW` translation |

### PowerShell Example (`POST /v1/translate`)

```powershell
$body = @{
  text = "Xin chào, bạn có muốn lập đội cùng tôi không?"
  source_language = "vi"
  target_language = "zh-CN"
  tone = "natural"
} | ConvertTo-Json

Invoke-RestMethod `
  -Method Post `
  -Uri "http://127.0.0.1:3000/v1/translate" `
  -ContentType "application/json; charset=utf-8" `
  -Body $body
```

---

## Environment Variables

See [.env.example](./.env.example). Startup fails fast via Zod validation if invalid or unsafe production settings are detected:
- `NODE_ENV=production` rejects `TRANSLATION_PROVIDER=mock` (never silently returns fake translations in production).
- `NODE_ENV=production` rejects `AUTH_MODE=disabled`.
- `AUTH_MODE=bearer` requires `BACKEND_API_SECRET` of at least 32 characters.

---

## Security & Privacy Notes

1. **Zero text logging or persistence**: Structured logs record only operational metadata (`requestId`, `method`, `route`, `statusCode`, `durationMs`, `provider`, `sourceLanguage`, `targetLanguage`, `textLength`, `errorCode`) and recursively redact sensitive keys (`text`, `sourceText`, `translated_text`, `authorization`, `apiKey`, `secret`, `token`, `password`).
2. **Authentication limitation**: Static secrets embedded in a public iOS app binary can be extracted; `AUTH_MODE=bearer` is strictly a server-side / staging / gateway boundary. Public mobile production deployments should adopt Apple App Attest or short-lived signed session tokens.
3. **Rate limiting limitation**: `InMemoryFixedWindowRateLimiter` ignores untrusted `X-Forwarded-For` headers unless `TRUST_PROXY=true` and is suitable only for single-instance deployments; horizontally scaled deployments require a shared store such as Redis.

---

## Docker (Local / Reproducible Build)

```powershell
cd backend
docker build -t transkey-ai-backend:local .
docker run --rm -p 3000:3000 `
  -e NODE_ENV=production `
  -e TRANSLATION_PROVIDER=none `
  -e AUTH_MODE=bearer `
  -e BACKEND_API_SECRET="replace-with-32-plus-char-random-secret" `
  transkey-ai-backend:local
```
