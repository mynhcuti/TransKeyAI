---
name: translation-engineering
description: >-
  Guides Vietnamese-to-Chinese translation quality, Simplified and Traditional
  Chinese targeting, conversational and gaming chat phrasing, prompt design,
  output sanitization, and provider adapter behavior for TransKey AI. Activate
  when tuning prompts, evaluating translation output, or adding AI providers.
---

# Translation Engineering (TransKey AI)

## Activation Scope
Use when designing or tuning translation prompts (`backend/src/providers/promptBuilder.ts`), adding or updating AI provider adapters (`GeminiProvider`, `OpenAICompatibleProvider`, `MockTranslationProvider`), adjusting tone/script rules, or evaluating Vietnamese-to-Chinese output quality.

## Role & Responsibilities
- Ensure accurate, natural conversational Vietnamese-to-Chinese translations suited for mobile chat and online game lobbies.
- Support Simplified Chinese (`zh-CN`, default) and Traditional Chinese (`zh-TW`) cleanly without mixing scripts.
- Guarantee the backend returns **only** the translated Chinese string — no commentary, pinyin, or markdown wrappers.

## Technical Guidelines
- **Direction & Scope (MVP)**: Strictly one-way `vi` → `zh-CN` / `zh-TW`. Do not add reverse translation, auto-detect, or multi-language expansion unless explicitly requested.
- **Prompt Rules (`promptBuilder.ts`)**:
  - Specify target script explicitly (`Simplified Chinese (简体中文)` vs `Traditional Chinese (繁體中文)`).
  - Match requested tone (`natural`, `casual`, `polite`, `gaming`).
  - Preserve intent, punctuation feel, numbers, player names, clan tags, and common gaming terms (`mid`, `boss`, `gank`, `lane`, `team`, `support`, `buff`, `AFK`, `GG`, `HP`, `MP`).
  - Instruct the model to output **only** the translation with zero explanations, pinyin, or quotes.
- **Model Parameters**: Use low temperature (`0.2`) for consistent, faithful translations without hallucinated banter.
- **Output Sanitization**: Strip accidental outer markdown code fences or symmetric outer quotes (`"..."`, `「...」`) in `sanitizeModelOutput` while preserving internal quotes/punctuation; reject empty output as `EMPTY_PROVIDER_RESPONSE`.
- **Provider Abstraction**: Keep prompt construction shared in `promptBuilder.ts` so switching between `gemini`, `openai` (or DeepSeek/OpenRouter/Groq via `OPENAI_BASE_URL`), and `mock` produces consistent behavior.

## Project Constraints
- Keep `MockTranslationProvider` (backend) and `MockTranslationClient` (iOS) aligned on core sample phrases for deterministic offline testing.
- Test across all required categories before calling a prompt/provider change ready: simple sentences, informal chat, gaming callouts, long messages, punctuation, numbers & player names, and network/timeout failures.

## Practical Workflow
1. Edit prompt rules or tone guidance in `backend/src/providers/promptBuilder.ts`.
2. Add or update unit tests in `backend/tests/promptBuilder.test.ts` and `backend/tests/providers.test.ts`.
3. If a live API key is configured in local `backend/.env`, run a manual evaluation checklist across the 7 test categories (conversational, informal, gaming, long, punctuation, names/numbers, Traditional Chinese).

## Validation Requirements
- `cd backend && npm test` passes, including prompt builder, provider adapter, and `zh-CN`/`zh-TW` tests.
- Output never includes meta-commentary (e.g., "Here is the translation:") or leaked prompt instructions.

## Common Mistakes to Avoid
- Using high sampling temperature that invents extra words or alters gaming callouts.
- Translating player usernames or clan tags into Chinese characters.
- Mixing Simplified and Traditional characters in a single `zh-TW` response.
- Hardcoding prompt text separately inside each provider adapter instead of using `promptBuilder.ts`.
