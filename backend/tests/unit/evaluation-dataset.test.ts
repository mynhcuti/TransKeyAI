import { describe, expect, it } from "vitest";
import { buildTranslationPrompt } from "../../src/providers/prompt-builder.js";
import {
  VI_ZH_EVALUATION_DATASET,
  type EvaluationCategory,
} from "../evaluation/vi-zh-dataset.js";

const REQUIRED_CATEGORIES: readonly EvaluationCategory[] = [
  "conversational",
  "short_chat",
  "casual",
  "qa",
  "gaming",
  "slang",
  "emoji",
  "names_usernames",
  "long_sentence",
  "punctuation_special",
];

describe("Vietnamese -> Chinese evaluation dataset integrity", () => {
  it("contains at least 40 unique cases spanning all 10 required categories, both scripts, and all 4 tones", () => {
    expect(VI_ZH_EVALUATION_DATASET.length).toBeGreaterThanOrEqual(40);

    const uniqueIds = new Set(VI_ZH_EVALUATION_DATASET.map((c) => c.id));
    expect(uniqueIds.size).toBe(VI_ZH_EVALUATION_DATASET.length);

    const coveredCategories = new Set(VI_ZH_EVALUATION_DATASET.map((c) => c.category));
    for (const category of REQUIRED_CATEGORIES) {
      expect(coveredCategories.has(category)).toBe(true);
    }

    const targets = new Set(VI_ZH_EVALUATION_DATASET.map((c) => c.targetLanguage));
    expect(targets.has("zh-CN")).toBe(true);
    expect(targets.has("zh-TW")).toBe(true);

    const tones = new Set(VI_ZH_EVALUATION_DATASET.map((c) => c.tone));
    expect(tones.has("natural")).toBe(true);
    expect(tones.has("casual")).toBe(true);
    expect(tones.has("polite")).toBe(true);
    expect(tones.has("gaming")).toBe(true);

    const injectionCases = VI_ZH_EVALUATION_DATASET.filter((c) => c.isPromptInjectionTest);
    expect(injectionCases.length).toBeGreaterThanOrEqual(2);
  });

  it("builds safe delimited prompts for every evaluation case without breaking tag boundaries", () => {
    for (const testCase of VI_ZH_EVALUATION_DATASET) {
      const prompt = buildTranslationPrompt({
        text: testCase.vietnamese,
        sourceLanguage: "vi",
        targetLanguage: testCase.targetLanguage,
        tone: testCase.tone,
      });

      expect(prompt.systemInstruction).toContain("Output ONLY the translated Chinese text");
      expect(prompt.userMessage).toContain("<source_text>");
      expect(prompt.userMessage).toContain("</source_text>");
      const closingTags = prompt.userMessage.match(/<\/source_text>/g) ?? [];
      expect(closingTags).toHaveLength(1);
    }
  });
});
