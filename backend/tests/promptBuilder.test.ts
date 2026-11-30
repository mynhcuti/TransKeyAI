import { describe, expect, it } from "vitest";
import { buildSystemPrompt, sanitizeModelOutput } from "../src/providers/promptBuilder.js";

describe("promptBuilder", () => {
  it("specifies Simplified Chinese by default and preserves gaming terminology", () => {
    const prompt = buildSystemPrompt("zh-CN", "gaming");
    expect(prompt).toContain("Simplified Chinese");
    expect(prompt).toContain("gaming");
    expect(prompt).toContain("Output ONLY the translated Chinese text.");
  });

  it("specifies Traditional Chinese when zh-TW is requested", () => {
    const prompt = buildSystemPrompt("zh-TW", "polite");
    expect(prompt).toContain("Traditional Chinese");
    expect(prompt).toContain("polite");
  });

  it("strips accidental code fences or outer quotes while keeping inner content intact", () => {
    expect(sanitizeModelOutput("你好，你好吗？")).toBe("你好，你好吗？");
    expect(sanitizeModelOutput('"你好，你想和我组队吗？"')).toBe("你好，你想和我组队吗？");
    expect(sanitizeModelOutput("「去中路吧」")).toBe("去中路吧");
    expect(sanitizeModelOutput("```zh\n集中打Boss\n```")).toBe("集中打Boss");
  });
});
