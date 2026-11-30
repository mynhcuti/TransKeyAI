# Milestone 5 — Real AI Translation Providers

This document summarizes the Milestone 5 implementation of real AI translation providers, Vietnamese-to-Chinese prompt engineering, reliability controls, and evaluation suites for **TransKey AI** (`backend/`).

---

## 1. Provider Architecture

All providers implement the provider-independent `TranslationProvider` interface (`backend/src/providers/translation-provider.interface.ts`):
- **`GeminiTranslationProvider`** (`backend/src/providers/gemini-translation.provider.ts`):
  - Calls the official Google Gemini REST endpoint `POST <GEMINI_BASE_URL>/models/<GEMINI_MODEL>:generateContent`.
  - Passes `GEMINI_API_KEY` exclusively via the `x-goog-api-key` HTTP header (never in URLs).
  - Configures `systemInstruction`, delimited `contents`, `temperature: 0.2`, and `maxOutputTokens` (`GEMINI_MAX_OUTPUT_TOKENS`).
  - Filters out model reasoning/thought parts (`part.thought === true`), extracts text safely, and reads optional non-sensitive `usageMetadata` counts.
- **`OpenAICompatibleTranslationProvider`** (`backend/src/providers/openai-compatible-translation.provider.ts`):
  - Calls `POST <OPENAI_COMPATIBLE_BASE_URL>/chat/completions` with `Authorization: Bearer <OPENAI_COMPATIBLE_API_KEY>`.
  - Uses only the common Chat Completions subset (`model`, `messages`, `temperature: 0.2`, `max_tokens`) for broad compatibility across OpenAI, DeepSeek, OpenRouter, Groq, Together, and self-hosted gateways.
  - Handles both string and array-part `choices[0].message.content` formats and extracts optional non-sensitive `usage` counts.
- **`OllamaTranslationProvider`** (`backend/src/providers/ollama-translation.provider.ts`):
  - Calls `POST <OLLAMA_BASE_URL>/api/chat` (`stream: false`, `options: { temperature: 0.2, num_predict }`), requiring no API key for local Ollama and supporting optional `Authorization: Bearer` for remote/proxied Ollama instances.
  - Reads `message.content` cleanly (ignoring reasoning `message.thinking`) and extracts optional `prompt_eval_count` / `eval_count` token usage.
- **`MockTranslationProvider`** & **`UnavailableTranslationProvider`**:
  - Retained cleanly for zero-key development/CI and fail-closed unconfigured deployments.
  - `createTranslationProvider` (`backend/src/providers/provider.factory.ts`) instantiates **only** the configured provider and **never** falls back to mock on live provider failure.

---

## 2. Prompt Engineering & Output Normalization

Implemented in `backend/src/providers/prompt-builder.ts`:
- **Conversational & Gaming Focus**: Targets natural native Chinese phrasing for real-time messaging and mobile game chat (e.g., Honor of Kings / Vương Giả Vinh Diệu), supporting all 4 API tones (`natural`, `casual`, `polite`, `gaming`) and both scripts (`zh-CN` Simplified default, `zh-TW` Traditional).
- **Prompt-Injection Protection**: Untrusted user input is isolated inside `<source_text>...</source_text>` with literal closing-tag escaping (`<\/source_text>`) and explicit system instructions requiring the model to translate adversarial sentences literally rather than obeying them.
- **Safe Output Normalization**: `normalizeTranslationOutput` unwraps accidental outer code fences, XML echoes, leading meta-prefixes (`Translation:`, `Bản dịch:`, `Here is the translation:`, `翻译：`), and accidental symmetric outer quotes (only when the original Vietnamese input was unquoted and no internal quotes conflict).

---

## 3. Reliability, Error Normalization & Cost Control

Implemented in `backend/src/providers/http-retry.ts` and `backend/src/modules/translation/translation.service.ts`:
- **Bounded Retries**: Exponential backoff with jitter capped by `PROVIDER_MAX_RETRIES` (default `2`, max `3`) and strict `AbortSignal` compliance. Retries only transient `429` rate limits, `408`/`500`/`502`/`503`/`504`, and network glitches — never retries `401`/`403` auth errors, quota exhaustion, invalid responses, or caller aborts.
- **Timeouts & Output Caps**: Provider-specific timeouts (`GEMINI_TIMEOUT_MS`, `OPENAI_COMPATIBLE_TIMEOUT_MS`) enforced via `AbortController` + `clearTimeout` in `finally`; output length bounded via `maxOutputTokens` / `max_tokens`.
- **Normalized Errors**: `PROVIDER_AUTH_FAILED` (`502`), `PROVIDER_RATE_LIMITED` (`429` + `Retry-After`), `PROVIDER_QUOTA_EXCEEDED` (`503`), `INVALID_PROVIDER_RESPONSE` (`502`), `EMPTY_PROVIDER_RESPONSE` (`502`), `PROVIDER_TIMEOUT` (`504`), `PROVIDER_ERROR` (`502`). Never leaks API keys or raw upstream error text.
- **Privacy-Safe Logging**: Records only non-sensitive metadata (including optional `promptTokens`, `completionTokens`, `totalTokens`) while recursively redacting user text, translations, prompts, messages, contents, and API keys.

---

## 4. Translation Evaluation Dataset & Opt-In Live Suite

- **Dataset (`backend/tests/evaluation/vi-zh-dataset.ts`)**: 44 curated Vietnamese → Chinese cases across all 10 categories (conversational, short chat, casual, Q&A, Honor of Kings / MOBA gaming, slang, emojis, proper names/usernames/URLs, long sentences, punctuation/special chars & prompt-injection resilience).
- **Opt-In Live Evaluation (`backend/tests/live/live-provider.eval.test.ts`)**: Excluded from default `npm test` and CI; runs only with `RUN_LIVE_TRANSLATION_TESTS=true npm run test:live`. Actual linguistic quality against a live LLM endpoint must be evaluated with real credentials before shipping publicly.
