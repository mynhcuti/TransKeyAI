# Milestone 6 — iOS Integration & Real Translation Workflow

This document summarizes the Milestone 6 end-to-end integration connecting **TransKey AI** (`TransKeyCore`, `TransKeyAI`, `TransKeyKeyboard`) to the Milestone 4/5 backend REST API (`POST /v1/translate`), targeted at **Arena of Valor Taiwan (傳說對決)** (`vi` → `zh-TW`, `gaming` tone).

---

## 1. Key Changes

### Environment & Configuration (`ios/Shared/Configuration/`)
- Added `DeploymentEnvironment` (`development`, `staging`, `production`) to `TransKeySettings` with backward-compatible `Codable` decoding, default environment URLs, and a one-tap **`applyTaiwanGamingPreset()`** (`vi` → `zh-TW` + `gaming`).
- Stored only non-secret preferences (language, tone, deployment environment, backend URL) in the App Group (`group.com.transkeyai.shared`). Zero API keys or static production bearer secrets are stored in iOS or App Group defaults.

### Extension-Safe Networking (`ios/Shared/Networking/TranslationAPIClient.swift`)
- Switched default `URLSession` creation to `URLSessionConfiguration.ephemeral` (no disk cache, no cookies, no credential storage, `waitsForConnectivity = false`, explicit request/resource timeouts).
- Reused a single ephemeral `URLSession` inside `KeyboardViewController` and invalidated it on `deinit`.
- Expanded error mapping for Milestone 5 backend responses: `503` → `.serviceUnavailable`, `504` / `PROVIDER_TIMEOUT` → `.timedOut`, `429` + `Retry-After` → `.rateLimited`, `401` → concise authorization error, `cannotConnectToHost` / `cannotFindHost` / `dnsLookupFailed` → `.backendUnreachable`.
- Preserved honest mock attribution: `KeyboardViewController` passes `response.isMock ?? isMock` so a backend running `MockTranslationProvider` still displays the `Mock` indicator.

### Keyboard UX & Taiwan Gaming Prompt (`ios/TransKeyKeyboard/` & `backend/`)
- Added an explicit **Cancel** state on the workspace Clear/Cancel button during `.translating` so users can abort in-flight requests without losing typed Vietnamese text; `viewWillDisappear` cancels and re-renders cleanly.
- Added an interactive **Tone pill** (`Gaming` / `Natural` / `Casual` / `Polite`) in the Translation Mode header; changing tone invalidates stale results cleanly.
- Enhanced `backend/src/providers/prompt-builder.ts` so `zh-TW` + `gaming` prioritizes natural Taiwan Traditional Chinese (台灣繁體中文 / 傳說對決) wording and avoids Mainland-only phrasing.
- Added the one-tap **Arena of Valor Taiwan (傳說對決)** preset and **Environment** picker in `SettingsView`, plus updated `PrivacyView` Full Access disclosures.

---

## 2. Security & Public Auth Limitation
- AI provider keys (`GEMINI_API_KEY`, `OPENAI_COMPATIBLE_API_KEY`, `OLLAMA_API_KEY`) remain strictly backend-only.
- Public mobile client authentication (Apple App Attest or short-lived signed session exchange) is **not** yet implemented; static bearer tokens must never be embedded in public iOS binaries. Controlled development/staging testing uses explicit backend configuration without shipping secrets in the app.

---

## 3. Manual Physical iPhone & Arena of Valor Taiwan Plan
See [docs/ARENA-OF-VALOR-TW-TEST-PLAN.md](./ARENA-OF-VALOR-TW-TEST-PLAN.md) for the complete 20-step physical-device checklist.
