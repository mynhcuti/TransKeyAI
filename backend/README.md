# TransKey AI — Backend REST API

Privacy-first **Fastify + strict TypeScript + Zod** REST API for the native iOS **TransKey AI** Vietnamese translation keyboard.

> **Milestone 5 Status**: Implements real AI translation adapters (**Google Gemini** official REST API and **OpenAI-compatible** Chat Completions API) behind the `TranslationProvider` abstraction, specialized Vietnamese → Chinese (`zh-CN` / `zh-TW`) conversational & gaming prompt engineering, prompt-injection isolation, safe output normalization, bounded retries with backoff/jitter, normalized error mapping, token-usage-only structured logs, 334 evaluation cases across 12 targets, and an opt-in live test suite — while keeping `MockTranslationProvider` for zero-key development and CI.

---

## Requirements

- **Node.js**: `>= 20.0.0` LTS (tested on Node 22 LTS / Node 26)
- Development and tests require Node.js 22.12+ on the Node 22 line, or Node.js 24 and later LTS versions supported by Vitest.
- **npm**: bundled with Node.js

---

## 1. Install Dependencies & Create `.env` (Windows PowerShell)

```powershell
cd backend
npm ci
Copy-Item .env.example .env
```

Never commit `.env` or real API keys to Git.

---

## 2. Configure a Translation Provider

### Option A — Mock Provider (Default, Zero API Keys Required)
Ideal for local development, UI work, and CI:
```env
TRANSLATION_PROVIDER=mock
AUTH_MODE=disabled
```
> Note: `TRANSLATION_PROVIDER=mock` is rejected automatically when `NODE_ENV=production`.

### Option B — Google Gemini (`TRANSLATION_PROVIDER=gemini`)
1. Obtain a Gemini API key from Google AI Studio and set it in `.env` (or your host's secret manager):
```env
TRANSLATION_PROVIDER=gemini
GEMINI_API_KEY=your-real-key-in-local-env-only
GEMINI_MODEL=gemini-2.5-flash-lite
GEMINI_TIMEOUT_MS=15000
```
- The API key is sent exclusively via the `x-goog-api-key` HTTP header (never in URLs, never logged, never returned to clients).
- Always verify active stable model IDs in Google AI Studio / `GET /v1beta/models` (for example `gemini-2.5-flash-lite`, `gemini-3.5-flash-lite`, or `gemini-3.8-flash`; `gemini-2.5-flash` is deprecated).

### Option C — OpenAI-Compatible API (`TRANSLATION_PROVIDER=openai-compatible`)
Works with OpenAI, DeepSeek, OpenRouter, Groq, Together, or self-hosted Chat Completions gateways:
```env
TRANSLATION_PROVIDER=openai-compatible
OPENAI_COMPATIBLE_API_KEY=your-real-key-in-local-env-only
OPENAI_COMPATIBLE_BASE_URL=https://api.openai.com/v1
OPENAI_COMPATIBLE_MODEL=gpt-4o-mini
OPENAI_COMPATIBLE_TIMEOUT_MS=15000
```

### Option D — Local / Self-Hosted Ollama (`TRANSLATION_PROVIDER=ollama`)
Run a local model (e.g., `ollama pull qwen2.5:7b`) with zero API keys required:
```env
TRANSLATION_PROVIDER=ollama
OLLAMA_BASE_URL=http://127.0.0.1:11434
OLLAMA_MODEL=qwen2.5:7b
OLLAMA_TIMEOUT_MS=30000
```
*(Set `OLLAMA_API_KEY` only if connecting to a remote Ollama server requiring Bearer auth.)*

---

## 3. Run the Backend & Send a Test Request

```powershell
npm run dev
```

Send a sample request in another PowerShell window (works immediately with `TRANSLATION_PROVIDER=mock` and no API key):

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

## 4. Automated Tests & Build

```powershell
npm run lint              # ESLint strict rules (no console, no unused vars, strict TS)
npm run typecheck         # TypeScript strict type checking (tsc --noEmit)
npm run test              # All unit + integration tests (mocked HTTP, zero API keys needed)
npm run test:unit         # Unit tests only (tests/unit/)
npm run test:integration  # Fastify integration tests only (tests/integration/)
npm run build             # Compile TypeScript to dist/
npm audit --omit=dev      # Production dependency vulnerability audit
```

---

## 5. Opt-In Live Provider Evaluation (Uses Real API Quota)

The live suite in `tests/live/live-provider.eval.test.ts` is **excluded from default `npm test` and CI**. To evaluate a real provider manually with your local `.env` credentials:

```powershell
$env:RUN_LIVE_TRANSLATION_TESTS = "true"
npm run test:live
# Optional: run all 44 dataset cases (consumes more API quota):
# $env:LIVE_EVAL_ALL = "true"; npm run test:live
```

- Uses only fictional test cases from `tests/evaluation/vi-zh-dataset.ts` (never real user messages).
- Consumes real API quota / billing according to your configured provider.
- Never prints API keys or raw user text.

---

## 6. Security & Privacy Notes

1. **Backend-only AI credentials**: Provider API keys live solely in backend environment variables and are never embedded in the iOS app or Keyboard Extension.
2. **Zero text logging or persistence**: Structured logs record only operational metadata (`requestId`, `method`, `route`, `statusCode`, `durationMs`, `provider`, `sourceLanguage`, `targetLanguage`, `textLength`, optional `promptTokens`/`completionTokens`/`totalTokens`, `errorCode`) and recursively redact sensitive keys (`text`, `sourceText`, `translated_text`, `prompt`, `messages`, `contents`, `authorization`, `x-goog-api-key`, `apiKey`, `secret`, `token`).
3. **Authentication limitation**: Do not embed a static `BACKEND_API_SECRET` in a public iOS binary. Public mobile production deployments should adopt Apple App Attest, short-lived signed session tokens, or user authentication.
4. **Rate limiting limitation**: `InMemoryFixedWindowRateLimiter` is single-instance only; horizontally scaled deployments require Redis or a shared distributed store.
5. **No silent mock fallback**: If a real provider fails or is misconfigured, the backend returns normalized `429`/`502`/`503`/`504` errors and never returns mock text.

---

## 7. API Endpoints & OpenAPI Spec

Full OpenAPI 3.1 contract: [docs/openapi.yaml](./docs/openapi.yaml)

| Method | Path | Auth | Description |
| --- | --- | --- | --- |
| `GET` | `/health` | Public | Liveness check (`status`, `version`, `translation_available`, `provider_mode`) |
| `GET` | `/v1/health` | Public | Versioned liveness check |
| `POST` | `/v1/translate` | Enforced when `AUTH_MODE=bearer` | Vietnamese to 12 targets (default zh-CN) |

### Staging smoke test

After deploying staging, set `TRANSKEY_BENCH_URL` to the HTTPS endpoint and supply
`TRANSKEY_BENCH_BEARER` through the environment when bearer authentication is enabled.
Run `npm run bench:latency -- --smoke` from `backend/`. This sends one fictional
Vietnamese gaming message and requires a non-empty Traditional Chinese translation
from a live provider. The command reports status and latency without printing the
translation or token. Run `npm run bench:latency` for the full sample set.

See [private mobile sessions](../docs/API_DOCUMENTATION.md#private-mobile-sessions) for iOS beta provisioning.
