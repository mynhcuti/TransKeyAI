import { SUPPORTED_TARGET_LANGUAGES, SUPPORTED_TONES } from "../../src/modules/translation/translation.schema.js";
import { multilingualCases, matchesTarget } from "../evaluation/multilingual.js";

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

describe("multilingual translation coverage", () => {
  for (const target of SUPPORTED_TARGET_LANGUAGES) {
    it("checks every tone, target and source boundary for " + target, () => {
      const cases = multilingualCases.filter(c => c.targetLanguage === target);
      expect(new Set(cases.map(c => c.tone))).toEqual(new Set(SUPPORTED_TONES));
      expect(new Set(cases.map(c => c.vietnamese)).size).toBeGreaterThanOrEqual(24);
      for (const c of cases) {
        const prompt = buildTranslationPrompt({
          text: c.vietnamese, sourceLanguage: "vi", targetLanguage: target, tone: c.tone,
        });
        expect(prompt.systemInstruction).toContain("Output ONLY the translated " + c.languageName + " text");
        expect(prompt.userMessage.match(/<\/source_text>/g)).toHaveLength(1);
        expect(matchesTarget(c, c.greeting)).toBe(true);
        expect(matchesTarget(c, "123 😅")).toBe(false);
      }
      const greetingCase = cases.find(c => c.id.endsWith("-hello"));
      if (!greetingCase) throw new Error("Missing greeting for " + target);
      expect(matchesTarget(greetingCase, "Xin chào")).toBe(false);
    });
  }
});
