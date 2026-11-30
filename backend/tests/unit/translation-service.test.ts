import { describe, expect, it } from "vitest";
import { TranslationService } from "../../src/modules/translation/translation.service.js";
import { MockTranslationProvider } from "../../src/providers/mock-translation.provider.js";
import type { TranslationProvider } from "../../src/providers/translation-provider.interface.js";
import { UnavailableTranslationProvider } from "../../src/providers/unavailable-translation.provider.js";
import { AppError } from "../../src/utils/errors.js";

const SAMPLE_PAYLOAD = {
  text: "Xin chào",
  source_language: "vi" as const,
  target_language: "zh-CN" as const,
  tone: "natural" as const,
};

describe("TranslationService", () => {
  it("returns normalized translation response with request correlation ID", async () => {
    const service = new TranslationService({
      provider: new MockTranslationProvider(),
      timeoutMs: 1000,
    });

    const result = await service.translate(SAMPLE_PAYLOAD, "req-123");
    expect(result).toEqual({
      success: true,
      translated_text: "你好",
      source_language: "vi",
      target_language: "zh-CN",
      request_id: "req-123",
      provider: "mock",
      is_mock: true,
    });
  });

  it("throws 503 TRANSLATION_SERVICE_UNAVAILABLE when provider is unconfigured", async () => {
    const service = new TranslationService({
      provider: new UnavailableTranslationProvider(),
      timeoutMs: 1000,
    });

    await expect(service.translate(SAMPLE_PAYLOAD, "req-unavail")).rejects.toMatchObject({
      statusCode: 503,
      code: "TRANSLATION_SERVICE_UNAVAILABLE",
    });
  });

  it("throws 504 PROVIDER_TIMEOUT when provider exceeds timeout", async () => {
    const slowProvider: TranslationProvider = {
      name: "slow",
      isMock: true,
      isAvailable: true,
      translate: (_input, signal) =>
        new Promise((_resolve, reject) => {
          signal.addEventListener("abort", () => {
            reject(new DOMException("Aborted", "AbortError"));
          });
        }),
    };

    const service = new TranslationService({
      provider: slowProvider,
      timeoutMs: 50,
    });

    await expect(service.translate(SAMPLE_PAYLOAD, "req-timeout")).rejects.toMatchObject({
      statusCode: 504,
      code: "PROVIDER_TIMEOUT",
    });
  });

  it("throws 502 EMPTY_PROVIDER_RESPONSE when provider returns blank text", async () => {
    const emptyProvider: TranslationProvider = {
      name: "empty",
      isMock: true,
      isAvailable: true,
      translate: async () => ({
        translatedText: "   ",
        provider: "empty",
        isMock: true,
      }),
    };

    const service = new TranslationService({
      provider: emptyProvider,
      timeoutMs: 1000,
    });

    await expect(service.translate(SAMPLE_PAYLOAD, "req-empty")).rejects.toMatchObject({
      statusCode: 502,
      code: "EMPTY_PROVIDER_RESPONSE",
    });
  });

  it("maps unexpected provider exceptions to 502 PROVIDER_ERROR without leaking details", async () => {
    const brokenProvider: TranslationProvider = {
      name: "broken",
      isMock: false,
      isAvailable: true,
      translate: async () => {
        throw new Error("Sensitive internal upstream secret=xyz");
      },
    };

    const service = new TranslationService({
      provider: brokenProvider,
      timeoutMs: 1000,
    });

    try {
      await service.translate(SAMPLE_PAYLOAD, "req-err");
      expect.fail("Expected PROVIDER_ERROR");
    } catch (error) {
      expect(error).toBeInstanceOf(AppError);
      expect((error as AppError).statusCode).toBe(502);
      expect((error as AppError).code).toBe("PROVIDER_ERROR");
      expect((error as AppError).message).not.toContain("secret=xyz");
    }
  });
});
