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

Explicitly translates Vietnamese (`vi`) text into Simplified Chinese (`zh-CN`, default) or Traditional Chinese (`zh-TW`).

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
| `target_language` | string | No | `"zh-CN"`, `"zh-TW"` | `"zh-CN"` |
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
| `400` | `UNSUPPORTED_LANGUAGE_PAIR` | Source/target language outside one-way `vi` → `zh-CN`/`zh-TW` |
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
| `AUTH_MODE` | `disabled` (dev/test only; rejected in prod) or `bearer` | `disabled` |
| `BACKEND_API_SECRET` | Required (`>= 32` chars) when `AUTH_MODE=bearer` | `""` |

## LibreTranslate preview

Select `TRANSLATION_PROVIDER=libretranslate` on a separate backend.
`LIBRETRANSLATE_BASE_URL` defaults to `http://127.0.0.1:5000`.
Set `LIBRETRANSLATE_API_KEY` only if the LibreTranslate instance requires a key.
The adapter assumes LibreTranslate 1.10 or a compatible API exposing `zh-Hans`
and `zh-Hant`. Install both target models and the Vietnamese-to-English model
for the Chinese preview. Tone settings are accepted by TransKey's API, but
LibreTranslate does not implement tone presets.

The preview IPA uses a separate bundle ID and App Group. In the companion app,
enter the test backend URL in Settings, then run a Sandbox translation to grant
local network access before using the keyboard. Use the private Wi-Fi address
of the **TransKey backend**, and leave its port restricted to that network.
The server's `provider` field is `libretranslate` on a successful translation.
