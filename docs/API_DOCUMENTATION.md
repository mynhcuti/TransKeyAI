# TransKey AI — Backend API Documentation

Base URL (local development): `http://127.0.0.1:3000`
Production deployments **must** use HTTPS (`https://your-domain.example.com`).

Formal OpenAPI 3.1 specification: [backend/docs/openapi.yaml](../backend/docs/openapi.yaml).

---

## 1. Health Check

`GET /health` and `GET /v1/health`

Returns service liveness and provider availability without requiring authentication or exposing secrets/infrastructure internals.

### Example Response (`200 OK`)

```json
{
  "status": "ok",
  "service": "transkey-ai-backend",
  "version": "v1",
  "translation_available": true,
  "provider_mode": "mock",
  "timestamp": "2026-11-30T07:00:00.000Z"
}
```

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
| `text` | string | Yes | Non-empty after trim, max `TRANSLATION_MAX_INPUT_LENGTH` (default `1000` chars); never silently truncated | — |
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
  "provider": "mock",
  "is_mock": true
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
| `429` | `RATE_LIMIT_EXCEEDED` | Client exceeded rate limit window |
| `502` | `PROVIDER_ERROR` / `EMPTY_PROVIDER_RESPONSE` | Provider failed or returned empty text |
| `503` | `TRANSLATION_SERVICE_UNAVAILABLE` | No provider configured (`TRANSLATION_PROVIDER=none`) |
| `504` | `PROVIDER_TIMEOUT` | Provider exceeded `TRANSLATION_TIMEOUT_MS` |
| `500` | `INTERNAL_SERVER_ERROR` | Unexpected internal server error (no stack traces leaked) |

---

## 4. Environment Configuration (`backend/.env.example`)

| Variable | Description | Default |
| --- | --- | --- |
| `NODE_ENV` | `development`, `test`, or `production` | `development` |
| `HOST` | Bind host | `127.0.0.1` (`0.0.0.0` in Docker) |
| `PORT` | HTTP listen port | `3000` |
| `LOG_LEVEL` | `fatal`, `error`, `warn`, `info`, `debug`, `silent` | `info` |
| `TRANSLATION_PROVIDER` | `mock` (dev/test only; rejected in prod) or `none` (503 fail-closed) | `none` |
| `TRANSLATION_MAX_INPUT_LENGTH` | Max trimmed input characters | `1000` |
| `TRANSLATION_TIMEOUT_MS` | Provider abort timeout (ms) | `12000` |
| `MAX_BODY_BYTES` | Max raw request payload bytes | `32768` |
| `RATE_LIMIT_MAX` | Max requests per window per client | `60` |
| `RATE_LIMIT_WINDOW_MS` | Fixed rate-limit window (ms) | `60000` |
| `TRUST_PROXY` | `"true"` only behind a trusted reverse proxy | `"false"` |
| `AUTH_MODE` | `disabled` (dev/test only; rejected in prod) or `bearer` | `disabled` |
| `BACKEND_API_SECRET` | Required (`>= 32` chars) when `AUTH_MODE=bearer` | `""` |
