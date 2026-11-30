# TransKey AI — Backend API Documentation

Base URL (local development): `http://localhost:3000`
Production deployments **must** use HTTPS (`https://your-domain.example.com`).

---

## 1. Health Check

`GET /health`

Returns service liveness and active translation provider metadata.

### Example Response (`200 OK`)

```json
{
  "status": "ok",
  "service": "transkey-ai-backend",
  "provider": "gemini",
  "timestamp": "2026-11-30T03:30:00.000Z"
}
```

---

## 2. Translate Text

`POST /v1/translate`

Translates Vietnamese text into Simplified Chinese (`zh-CN`, default) or Traditional Chinese (`zh-TW`).

### Request Headers

| Header | Value |
| --- | --- |
| `Content-Type` | `application/json` |
| `Accept` | `application/json` |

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
| `text` | string | Yes | Non-empty after trim, max `MAX_TEXT_LENGTH` (default `1000` chars) | — |
| `source_language` | string | No | `"vi"` | `"vi"` |
| `target_language` | string | No | `"zh-CN"`, `"zh-TW"` | `"zh-CN"` |
| `tone` | string | No | `"natural"`, `"casual"`, `"polite"`, `"gaming"` | `"natural"` |

Unknown fields are rejected (`strict` schema validation).

### Success Response (`200 OK`)

```json
{
  "success": true,
  "translated_text": "你好，你想和我组队吗？",
  "source_language": "vi",
  "target_language": "zh-CN"
}
```

### Rate Limit Headers

Included on `/v1/translate` responses:

- `X-RateLimit-Limit`: Maximum requests allowed in the current window
- `X-RateLimit-Remaining`: Remaining requests in the current window
- `X-RateLimit-Reset`: Unix epoch timestamp (seconds) when the window resets
- `Retry-After`: Seconds to wait (present on `429` responses)
- `X-Request-Id`: Unique correlation UUID per request

---

## 3. Error Responses

All error responses follow one envelope:

```json
{
  "success": false,
  "error": {
    "code": "VALIDATION_ERROR",
    "message": "text: text must not be empty"
  }
}
```

| HTTP Status | Error Code | Meaning |
| --- | --- | --- |
| `400` | `INVALID_JSON` | Malformed JSON request body |
| `400` | `VALIDATION_ERROR` | Empty text, oversized text, unsupported language, invalid tone, or unknown field |
| `404` | `NOT_FOUND` | Unknown endpoint |
| `429` | `RATE_LIMIT_EXCEEDED` | Client exceeded per-IP rate limit |
| `429` | `UPSTREAM_RATE_LIMITED` | Upstream AI provider rate limit reached |
| `502` | `PROVIDER_ERROR` / `PROVIDER_UNAVAILABLE` / `EMPTY_PROVIDER_RESPONSE` | Upstream AI provider failed or returned empty output |
| `504` | `PROVIDER_TIMEOUT` | Upstream AI provider exceeded `PROVIDER_TIMEOUT_MS` |
| `500` | `INTERNAL_SERVER_ERROR` | Unexpected backend error |

---

## 4. Provider Configuration (`.env`)

| Variable | Description | Default |
| --- | --- | --- |
| `TRANSLATION_PROVIDER` | `mock`, `gemini`, or `openai` | `mock` |
| `GEMINI_API_KEY` | Required when `TRANSLATION_PROVIDER=gemini` (sent via `x-goog-api-key` header) | `""` |
| `GEMINI_MODEL` | Gemini model ID | `gemini-2.5-flash` |
| `OPENAI_API_KEY` | Required when `TRANSLATION_PROVIDER=openai` | `""` |
| `OPENAI_MODEL` | OpenAI-compatible model ID | `gpt-4o-mini` |
| `OPENAI_BASE_URL` | Base URL for OpenAI, OpenRouter, DeepSeek, Groq, etc. | `https://api.openai.com/v1` |
| `MAX_TEXT_LENGTH` | Max input characters | `1000` |
| `PROVIDER_TIMEOUT_MS` | Upstream call abort timeout (ms) | `12000` |
| `RATE_LIMIT_WINDOW_MS` | Per-IP rate limit window (ms) | `60000` |
| `RATE_LIMIT_MAX_REQUESTS` | Per-IP max requests per window | `60` |
