# TransKey AI — Backend API Documentation

Base URL (local development): `http://127.0.0.1:3000`
Production deployments **must** use HTTPS (`https://your-domain.example.com`).

Formal OpenAPI 3.1 specification: [backend/docs/openapi.yaml](../backend/docs/openapi.yaml).

---

## 1. Health Check

`GET /health` and `GET /v1/health`

Returns service liveness and provider availability without requiring authentication or exposing secrets, model names, or upstream URLs.

### Example Response (`200 OK`)

```json
{
  "status": "ok",
  "service": "transkey-ai-backend",
  "version": "v1",
  "translation_available": true,
  "provider_mode": "configured",
  "timestamp": "2026-11-30T07:30:00.000Z"
}
```

`provider_mode` is one of `"mock"`, `"configured"` (`gemini` or `openai-compatible`), or `"unconfigured"` (`none`).

---

## 2. Translate Text

`POST /v1/translate`

Explicitly translates Vietnamese (`vi`) text to one of 12 targets.

### Request Headers

| Header | Value |
| --- | --- |
| `Content-Type` | `application/json` |
| `Accept` | `application/json` |
| `Authorization` | `Bearer <token>` (required only when `AUTH_MODE=bearer`) |

### Request Body

```json
{
  "text": "Xin chào, bạn có muốn lập đội cùng tôi không?",
  "source_language": "vi",
  "target_language": "zh-CN",
  "tone": "natural"
}
```

| Field | Type | Required | Allowed Values / Constraints | Default |
| --- | --- | --- | --- | --- |
| `text` | string | Yes | Non-empty after trim, max `TRANSLATION_MAX_INPUT_LENGTH` (default `1000` Unicode grapheme clusters); never silently truncated | — |
| `source_language` | string | No | `"vi"` | `"vi"` |
| `target_language` | string | No | `zh-CN`, `zh-TW`, `en`, `ja`, `ko`, `th`, `id`, `fr`, `de`, `es`, `pt`, `ru` | `"zh-CN"` |
| `tone` | string | No | `"natural"`, `"casual"`, `"polite"`, `"gaming"` | `"natural"` |

Unknown fields (including client-supplied provider names) are rejected (`strict` schema validation).

### Success Response (`200 OK`)

```json
{
  "success": true,
  "translated_text": "你好，你想和我组队吗？",
  "source_language": "vi",
  "target_language": "zh-CN",
  "request_id": "550e8400-e29b-41d4-a716-446655440000",
  "provider": "gemini",
  "is_mock": false
}
```

### Response Headers

- `X-Request-Id`: Unique correlation UUID per request
- `X-RateLimit-Limit`, `X-RateLimit-Remaining`, `X-RateLimit-Reset`: Fixed-window rate limit headers on `/v1/translate`
- `Retry-After`: Seconds to wait (present on `429` responses)
- Security headers: `X-Content-Type-Options: nosniff`, `X-Frame-Options: DENY`, `Referrer-Policy: no-referrer`, `Content-Security-Policy: default-src 'none'; frame-ancestors 'none'`, `Cache-Control: no-store`

---

## 3. Error Responses

All error responses across all endpoints share one consistent envelope:

```json
{
  "success": false,
  "request_id": "550e8400-e29b-41d4-a716-446655440000",
  "error": {
    "code": "VALIDATION_ERROR",
    "message": "text: text must not be empty"
  }
}
```

| HTTP Status | Error Code | Meaning |
| --- | --- | --- |
| `400` | `INVALID_JSON` | Malformed JSON request body |
| `400` | `VALIDATION_ERROR` | Empty/null/missing text, oversized text, invalid tone, or unknown field |
| `400` | `UNSUPPORTED_LANGUAGE_PAIR` | Unsupported source or target language |
| `401` | `AUTHENTICATION_REQUIRED` | Missing `Authorization` header when `AUTH_MODE=bearer` |
| `401` | `INVALID_AUTHENTICATION` | Invalid scheme or credential when `AUTH_MODE=bearer` |
| `404` | `NOT_FOUND` | Unknown endpoint |
| `413` | `PAYLOAD_TOO_LARGE` | Raw JSON body exceeds `MAX_BODY_BYTES` (default `32768`) |
| `415` | `UNSUPPORTED_MEDIA_TYPE` | Non-JSON `Content-Type` |
| `429` | `RATE_LIMIT_EXCEEDED` | Client exceeded backend rate limit window |
| `429` | `PROVIDER_RATE_LIMITED` | Upstream AI provider rate limited the request (includes `Retry-After` when available) |
| `502` | `PROVIDER_AUTH_FAILED` | Upstream AI provider rejected server credentials (never leaks API key) |
| `502` | `INVALID_PROVIDER_RESPONSE` | Upstream AI provider returned malformed JSON or missing output structure |
| `502` | `EMPTY_PROVIDER_RESPONSE` | Upstream AI provider returned empty translation text |
| `502` | `PROVIDER_ERROR` | Upstream AI provider failed or returned an unexpected error |
| `503` | `TRANSLATION_SERVICE_UNAVAILABLE` | No provider configured (`TRANSLATION_PROVIDER=none`) |
| `503` | `PROVIDER_QUOTA_EXCEEDED` | Upstream AI provider quota / billing limit exhausted |
| `504` | `PROVIDER_TIMEOUT` | Upstream AI provider exceeded configured timeout |
| `500` | `INTERNAL_SERVER_ERROR` | Unexpected internal server error (no stack traces leaked) |

---

## 4. Environment Configuration (`backend/.env.example`)

| Variable | Description | Default |
| --- | --- | --- |
| `NODE_ENV` | `development`, `test`, or `production` | `development` |
| `HOST` | Bind host | `127.0.0.1` (`0.0.0.0` in Docker) |
| `PORT` | HTTP listen port | `3000` |
| `LOG_LEVEL` | `fatal`, `error`, `warn`, `info`, `debug`, `silent` | `info` |
| `TRANSLATION_PROVIDER` | `mock` (dev/test only), `gemini`, `openai-compatible`, `ollama`, or `none` | `none` |
| `GEMINI_API_KEY` | Required when `TRANSLATION_PROVIDER=gemini` (sent via `x-goog-api-key` header) | `""` |
| `GEMINI_MODEL` | Required when `TRANSLATION_PROVIDER=gemini` (never hardcoded in logic; e.g., `gemini-2.5-flash-lite`) | `""` |
| `GEMINI_BASE_URL` | Google Gemini REST API base URL | `https://generativelanguage.googleapis.com/v1beta` |
| `GEMINI_TIMEOUT_MS` | Gemini request abort timeout (ms) | `15000` |
| `GEMINI_MAX_OUTPUT_TOKENS` | Output token cap for cost control | `1024` |
| `OPENAI_COMPATIBLE_API_KEY` | Required when `TRANSLATION_PROVIDER=openai-compatible` | `""` |
| `OPENAI_COMPATIBLE_BASE_URL` | Required base URL (e.g., `https://api.openai.com/v1`, DeepSeek, OpenRouter, Groq) | `""` |
| `OPENAI_COMPATIBLE_MODEL` | Required model name (e.g., `gpt-4o-mini`, `deepseek-chat`) | `""` |
| `OPENAI_COMPATIBLE_TIMEOUT_MS` | OpenAI-compatible request abort timeout (ms) | `15000` |
| `OPENAI_COMPATIBLE_MAX_OUTPUT_TOKENS` | Output token cap for cost control | `1024` |
| `OLLAMA_BASE_URL` | Ollama server base URL (calls `/api/chat`) | `http://127.0.0.1:11434` |
| `OLLAMA_MODEL` | Required when `TRANSLATION_PROVIDER=ollama` (e.g., `qwen2.5:7b`) | `""` |
| `OLLAMA_API_KEY` | Optional Bearer token for authenticated remote Ollama endpoints | `""` |
| `OLLAMA_TIMEOUT_MS` | Ollama request abort timeout (ms) | `30000` |
| `OLLAMA_MAX_OUTPUT_TOKENS` | Output token cap (`num_predict`) | `1024` |
| `PROVIDER_MAX_RETRIES` | Max bounded retries for transient `429`/`5xx`/network errors (`0..3`) | `2` |
| `PROVIDER_RETRY_BASE_DELAY_MS` | Exponential backoff base delay with jitter (ms) | `250` |
| `TRANSLATION_MAX_INPUT_LENGTH` | Max trimmed input characters | `1000` |
| `TRANSLATION_TIMEOUT_MS` | Default timeout for mock/fallback providers (ms) | `15000` |
| `MAX_BODY_BYTES` | Max raw request payload bytes | `32768` |
| `RATE_LIMIT_MAX` | Max requests per window per client | `60` |
| `RATE_LIMIT_WINDOW_MS` | Fixed rate-limit window (ms) | `60000` |
| `TRUST_PROXY` | `"true"` only behind a trusted reverse proxy | `"false"` |
| `AUTH_MODE` | `disabled` (dev/test only; rejected in prod), `public` (keyless rate-limited mode), or `bearer` | `disabled` |
| `BACKEND_API_SECRET` | Required (`>= 32` chars) when `AUTH_MODE=bearer` | `""` |

## Private mobile sessions

1. Deploy the updated backend with AUTH_MODE=bearer over HTTPS. Keep BACKEND_API_SECRET private on the server. The existing server credential remains valid.
2. Run `node scripts/issue-session.mjs --renew` in backend/ for a renewable installation. Omit --renew to create a temporary v0.3.0 code. Keep both terminal output and the code private.
3. Put the printed `digest:expiry:renew` entry in MOBILE_SESSIONS. An existing `digest:expiry` can opt in by appending `:renew` before the initial code expires. Separate entries with commas. Reload the service after changes. Keep the entry after the enrollment deadline. Removing it and reloading revokes all associated sessions. Rotating BACKEND_API_SECRET also invalidates issued tokens.
4. In Cài đặt → Kết nối máy chủ dịch → Cấu hình máy chủ (Nâng cao), turn off Demo, set the final HTTPS base URL and pair before the 24-hour deadline. An existing unexpired code migrates on first live use. Both signed targets require the same App Group and the keyboard needs Full Access. A code can enroll multiple installations during its initial window. Use separate codes for independent revocation.
5. Re-pair after losing the device key, revocation or 90 days without a successful renewal. Deleting the local entry alone does not revoke other devices.

A personal code registered as `digest:never:renew` can pair again at any time until the operator removes its entry. Keep the original code private. Device session lifetimes are unchanged.

### POST /v1/session/refresh

Only registered in bearer mode. Send an empty POST with Authorization Bearer containing a valid renewable pairing code or an r1 refresh credential. No source text, cookies or provider requests. Required headers are X-Device-Key (standard padded Base64 raw Ed25519 public key), X-Device-Stamp (Unix seconds, a dot and a fresh UUID) and X-Device-Signature (standard padded Base64 signature of the UTF-8 string below, using LF separators and no final newline).

```text
TransKeyAI.refresh.v1
<stamp>
<credential without Bearer prefix>
```

Returns access_token (a1, for translations), expires_in (86400 seconds), refresh_token (r1, bound to the device key), refresh_expires_in (7776000 seconds). All tokens are opaque to clients. The client renews on demand. The backend returns 401 for invalid proofs or credentials and 429 for rate limiting. Allow five minutes of clock skew. No background polling.

The server signs tokens using a domain-separated key derived from the server secret. Access tokens are bearer credentials. Device key possession is required to renew. There is no hardware attestation. Earlier refresh credentials remain valid with the same private key until their own expiry or revocation. This supports retries after a lost response. Replay protection for individual proofs is in-memory per process and resets on restart. Revocation persists through the Render configuration. Do not restore removed entries.

## Translation evaluation

The offline suite checks prompt construction and response heuristics. The live suite uses provider quota and requires RUN_LIVE_TRANSLATION_TESTS=true with a configured provider. Run npm run test:live for the smoke set or also set LIVE_EVAL_ALL=true for 46 Chinese cases plus 24 inputs across 12 targets. Script and greeting checks cannot establish fluency, meaning or regional accuracy.
