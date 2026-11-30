import { describe, expect, it } from "vitest";
import { validateTranslateRequest } from "../../src/modules/translation/translation.schema.js";
import { AppError } from "../../src/utils/errors.js";

describe("validateTranslateRequest", () => {
  it("validates a minimal payload and applies vi -> zh-CN defaults", () => {
    const result = validateTranslateRequest({ text: "  Xin chào  " }, 1000);
    expect(result).toEqual({
      text: "Xin chào",
      source_language: "vi",
      target_language: "zh-CN",
      tone: "natural",
    });
  });

  it("accepts Traditional Chinese and explicit gaming tone", () => {
    const result = validateTranslateRequest(
      {
        text: "Tập trung đánh boss",
        source_language: "vi",
        target_language: "zh-TW",
        tone: "gaming",
      },
      1000
    );
    expect(result.target_language).toBe("zh-TW");
    expect(result.tone).toBe("gaming");
  });

  it("rejects empty, whitespace-only, missing, or null text", () => {
    for (const badBody of [{ text: "" }, { text: "   \n\t " }, {}, { text: null }, null, []]) {
      expect(() => validateTranslateRequest(badBody, 1000)).toThrow(AppError);
      try {
        validateTranslateRequest(badBody, 1000);
      } catch (err) {
        expect((err as AppError).statusCode).toBe(400);
        expect((err as AppError).code).toBe("VALIDATION_ERROR");
      }
    }
  });

  it("rejects oversized text without silently truncating", () => {
    try {
      validateTranslateRequest({ text: "a".repeat(51) }, 50);
      expect.fail("Expected VALIDATION_ERROR");
    } catch (err) {
      expect(err).toBeInstanceOf(AppError);
      expect((err as AppError).statusCode).toBe(400);
      expect((err as AppError).code).toBe("VALIDATION_ERROR");
      expect((err as AppError).message).toContain("50 characters");
    }
  });

  it("rejects unsupported language pairs with UNSUPPORTED_LANGUAGE_PAIR", () => {
    const invalidPairs = [
      { text: "Hello", source_language: "en", target_language: "zh-CN" },
      { text: "你好", source_language: "zh-CN", target_language: "vi" },
      { text: "Xin chào", source_language: "vi", target_language: "ja" },
      { text: "Xin chào", source_language: "vi", target_language: "en" },
    ];

    for (const body of invalidPairs) {
      try {
        validateTranslateRequest(body, 1000);
        expect.fail("Expected UNSUPPORTED_LANGUAGE_PAIR");
      } catch (err) {
        expect(err).toBeInstanceOf(AppError);
        expect((err as AppError).statusCode).toBe(400);
        expect((err as AppError).code).toBe("UNSUPPORTED_LANGUAGE_PAIR");
      }
    }
  });

  it("rejects unknown fields including client-supplied provider names", () => {
    try {
      validateTranslateRequest(
        { text: "Xin chào", provider: "openai", extra: true },
        1000
      );
      expect.fail("Expected VALIDATION_ERROR");
    } catch (err) {
      expect(err).toBeInstanceOf(AppError);
      expect((err as AppError).statusCode).toBe(400);
      expect((err as AppError).code).toBe("VALIDATION_ERROR");
    }
  });
});
