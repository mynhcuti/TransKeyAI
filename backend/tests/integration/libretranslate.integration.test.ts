import { describe, expect, it, vi } from "vitest";
import { buildApp } from "../../src/app.js";
import { loadConfig } from "../../src/config/env.js";
import type { FetchLike } from "../../src/providers/gemini-translation.provider.js";

const config = () => loadConfig({
  NODE_ENV: "test",
  TRANSLATION_PROVIDER: "libretranslate",
  LIBRETRANSLATE_BASE_URL: "http://localhost:5000/",
  PROVIDER_MAX_RETRIES: "0",
});

describe("LibreTranslate through the TransKey API", () => {
  it.each([
    ["zh-CN", "zh-Hans", "你好"],
    ["zh-TW", "zh-Hant", "謝謝你"],
  ])("maps %s to %s and keeps the existing API response", async (target, apiTarget, result) => {
    const fetchFn = vi.fn<FetchLike>(async () => Response.json({ translatedText: result }));
    const app = buildApp({ config: config(), fetchFn });
    try {
      const response = await app.inject({
        method: "POST",
        url: "/v1/translate",
        payload: { text: "Xin chào", target_language: target, tone: "gaming" },
      });
      expect(response.statusCode).toBe(200);
      expect(response.json()).toMatchObject({
        translated_text: result,
        source_language: "vi",
        target_language: target,
        provider: "libretranslate",
        is_mock: false,
      });
      const call = fetchFn.mock.calls[0];
      expect(call).toBeDefined();
      const [url, request] = call ?? [];
      expect(url).toBe("http://localhost:5000/translate");
      expect(request?.redirect).toBe("error");
      expect(request?.signal).toBeInstanceOf(AbortSignal);
      expect(JSON.parse(String(request?.body))).toEqual({
        q: "Xin chào",
        source: "vi",
        target: apiTarget,
        format: "text",
      });
    } finally {
      await app.close();
    }
  });

  it.each([
    [200, { translatedText: [] }, 502, "INVALID_PROVIDER_RESPONSE"],
    [200, { translatedText: " " }, 502, "EMPTY_PROVIDER_RESPONSE"],
    [429, { error: "slow down" }, 429, "PROVIDER_RATE_LIMITED"],
  ])("handles upstream status %s with body %o", async (status, body, expected, code) => {
    const fetchFn = vi.fn<FetchLike>(async () =>
      Response.json(body, { status, headers: { "Retry-After": "6" } })
    );
    const app = buildApp({ config: config(), fetchFn });
    try {
      const response = await app.inject({
        method: "POST",
        url: "/v1/translate",
        payload: { text: "Xin chào", target_language: "zh-TW" },
      });
      expect(response.statusCode).toBe(expected);
      expect(response.json()).toMatchObject({ error: { code } });
      if (status === 429) {
        expect(response.headers["retry-after"]).toBe("6");
      }
    } finally {
      await app.close();
    }
  });
});
