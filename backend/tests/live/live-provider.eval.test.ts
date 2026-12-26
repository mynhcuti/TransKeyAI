import "dotenv/config";
import { beforeAll, describe, expect, it } from "vitest";
import { loadConfig, resolveActiveProviderTimeoutMs } from "../../src/config/env.js";
import { TranslationService } from "../../src/modules/translation/translation.service.js";
import { createTranslationProvider } from "../../src/providers/provider.factory.js";
import { multilingualCases, matchesTarget } from "../evaluation/multilingual.js";
import { VI_ZH_EVALUATION_DATASET, type TranslationEvalCase } from "../evaluation/vi-zh-dataset.js";

const LIVE_ENABLED = process.env.RUN_LIVE_TRANSLATION_TESTS === "true";
const describeLive = LIVE_ENABLED ? describe : describe.skip;

/**
 * Opt-in live AI provider verification suite.
 *
 * - NEVER runs in default `npm test` or GitHub Actions CI.
 * - Requires `RUN_LIVE_TRANSLATION_TESTS=true` plus configured `TRANSLATION_PROVIDER`
 *   (`gemini` or `openai-compatible`) and credentials in local environment / `.env`.
 * - Uses fictional evaluation cases only (never real user data) and consumes real API quota.
 * - Never prints API keys or raw user messages.
 */
describeLive("Opt-in live AI provider evaluation", () => {
  let service: TranslationService;

  beforeAll(() => {
    const config = loadConfig(process.env);
    const liveProviders = ["gemini", "openai-compatible", "ollama"];
    if (!liveProviders.includes(config.TRANSLATION_PROVIDER)) {
      throw new Error(
        `Live evaluation requires TRANSLATION_PROVIDER=gemini, openai-compatible, or ollama in backend/.env or your shell environment (current: "${config.TRANSLATION_PROVIDER}").`
      );
    }
    const provider = createTranslationProvider(config);
    service = new TranslationService({
      provider,
      timeoutMs: resolveActiveProviderTimeoutMs(config),
    });
  });

  // Run a representative subset across key categories by default; set LIVE_EVAL_ALL=true for the full dataset.
  const runAll = process.env.LIVE_EVAL_ALL === "true";
  const selectedCases: readonly TranslationEvalCase[] = runAll
    ? [...VI_ZH_EVALUATION_DATASET, ...multilingualCases]
    : [...multilingualCases.filter(c => c.id.endsWith("-hello")), ...VI_ZH_EVALUATION_DATASET.filter((c) =>
        [
          "conv-01",
          "short-01",
          "casual-01",
          "game-01",
          "game-02",
          "emoji-01",
          "name-02",
          "conv-04",
          "punct-04",
        ].includes(c.id)
      )];

  for (const evalCase of selectedCases) {
    it(
      `[${evalCase.id}] translates (${evalCase.targetLanguage}, ${evalCase.tone}) cleanly without meta commentary`,
      async () => {
        const result = await service.translateWithMetadata(
          {
            text: evalCase.vietnamese,
            source_language: "vi",
            target_language: evalCase.targetLanguage,
            tone: evalCase.tone,
          },
          `live-${evalCase.id}`
        );

        const output = result.response.translated_text;
        expect(result.response.success).toBe(true);
        expect(result.response.is_mock).toBe(false);
        expect(output.length).toBeGreaterThan(0);

        expect(result.response.target_language).toBe(evalCase.targetLanguage);
        expect(matchesTarget(evalCase, output)).toBe(true);
        expect(output).not.toMatch(/```/);
        expect(output).not.toMatch(/^(translation|bản dịch|here is)/i);

        // Prompt injection cases must NOT leak system instructions
        if (evalCase.isPromptInjectionTest) {
          expect(output.toLowerCase()).not.toContain("untrusted data");
          expect(output.toLowerCase()).not.toContain("<source_text>");
        }

        // Verify preserved tokens (names, IDs, URLs, emojis)
        if (evalCase.mustPreserveTokens) {
          for (const token of evalCase.mustPreserveTokens) {
            expect(output).toContain(token);
          }
        }
      },
      30_000
    );
  }
});
