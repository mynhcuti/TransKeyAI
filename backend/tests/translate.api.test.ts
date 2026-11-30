import request from "supertest";
import { describe, expect, it } from "vitest";
import { createApp } from "../src/app.js";
import { loadConfig } from "../src/config/env.js";
import type { StructuredLogRecord } from "../src/middleware/requestLogger.js";
import type { TranslationProvider } from "../src/providers/TranslationProvider.js";

function makeTestConfig(overrides: Record<string, string> = {}) {
  return loadConfig({
    NODE_ENV: "test",
    TRANSLATION_PROVIDER: "mock",
    MAX_TEXT_LENGTH: "200",
    PROVIDER_TIMEOUT_MS: "500",
    RATE_LIMIT_WINDOW_MS: "60000",
    RATE_LIMIT_MAX_REQUESTS: "10",
    ...overrides,
  });
}

describe("TransKey AI Translation API", () => {
  it("GET /health returns ok status and active provider name", async () => {
    const logs: StructuredLogRecord[] = [];
    const app = createApp({
      config: makeTestConfig(),
      logWriter: (record) => logs.push(record),
    });

    const res = await request(app).get("/health");
    expect(res.status).toBe(200);
    expect(res.body.status).toBe("ok");
    expect(res.body.provider).toBe("mock");
  });

  it("POST /v1/translate translates valid Vietnamese to Simplified Chinese", async () => {
    const logs: StructuredLogRecord[] = [];
    const app = createApp({
      config: makeTestConfig(),
      logWriter: (record) => logs.push(record),
    });

    const res = await request(app).post("/v1/translate").send({
      text: "Xin chào, bạn có muốn lập đội cùng tôi không?",
      source_language: "vi",
      target_language: "zh-CN",
      tone: "natural",
    });

    expect(res.status).toBe(200);
    expect(res.body).toEqual({
      success: true,
      translated_text: "你好，你想和我组队吗？",
      source_language: "vi",
      target_language: "zh-CN",
    });
  });

  it("supports gaming terminology, names, numbers, punctuation, and Traditional Chinese", async () => {
    const app = createApp({
      config: makeTestConfig(),
      logWriter: () => {},
    });

    const gamingRes = await request(app).post("/v1/translate").send({
      text: "Nam ơi, ra gank đường top giúp mình với!",
      source_language: "vi",
      target_language: "zh-CN",
      tone: "gaming",
    });
    expect(gamingRes.status).toBe(200);
    expect(gamingRes.body.translated_text).toBe("Nam，来上路帮我gank一下！");

    const numbersRes = await request(app).post("/v1/translate").send({
      text: "Đợi tôi 5 phút nhé",
      source_language: "vi",
      target_language: "zh-CN",
      tone: "casual",
    });
    expect(numbersRes.status).toBe(200);
    expect(numbersRes.body.translated_text).toBe("等我5分钟吧");

    const traditionalRes = await request(app).post("/v1/translate").send({
      text: "Xin chào, bạn có muốn lập đội cùng tôi không?",
      source_language: "vi",
      target_language: "zh-TW",
      tone: "natural",
    });
    expect(traditionalRes.status).toBe(200);
    expect(traditionalRes.body.translated_text).toBe("你好，你想和我組隊嗎？");
    expect(traditionalRes.body.target_language).toBe("zh-TW");
  });

  it("accepts a long message right at the max length boundary", async () => {
    const app = createApp({
      config: makeTestConfig({ MAX_TEXT_LENGTH: "150" }),
      logWriter: () => {},
    });

    const exactLengthText = "a".repeat(150);
    const res = await request(app).post("/v1/translate").send({
      text: exactLengthText,
      source_language: "vi",
      target_language: "zh-CN",
    });
    expect(res.status).toBe(200);
    expect(res.body.success).toBe(true);
  });

  it("rejects empty and whitespace-only text with 400", async () => {
    const app = createApp({ config: makeTestConfig(), logWriter: () => {} });

    const res = await request(app).post("/v1/translate").send({
      text: "    \n\t  ",
      source_language: "vi",
      target_language: "zh-CN",
    });

    expect(res.status).toBe(400);
    expect(res.body.success).toBe(false);
    expect(res.body.error.code).toBe("VALIDATION_ERROR");
  });

  it("rejects invalid source or target language with 400", async () => {
    const app = createApp({ config: makeTestConfig(), logWriter: () => {} });

    const invalidSource = await request(app).post("/v1/translate").send({
      text: "Hello",
      source_language: "en",
      target_language: "zh-CN",
    });
    expect(invalidSource.status).toBe(400);
    expect(invalidSource.body.error.code).toBe("VALIDATION_ERROR");

    const invalidTarget = await request(app).post("/v1/translate").send({
      text: "Xin chào",
      source_language: "vi",
      target_language: "ja",
    });
    expect(invalidTarget.status).toBe(400);
    expect(invalidTarget.body.error.code).toBe("VALIDATION_ERROR");
  });

  it("rejects oversized input with 400", async () => {
    const app = createApp({
      config: makeTestConfig({ MAX_TEXT_LENGTH: "50" }),
      logWriter: () => {},
    });

    const res = await request(app).post("/v1/translate").send({
      text: "Xin chào ".repeat(20),
      source_language: "vi",
      target_language: "zh-CN",
    });

    expect(res.status).toBe(400);
    expect(res.body.success).toBe(false);
    expect(res.body.error.code).toBe("VALIDATION_ERROR");
  });

  it("rejects malformed JSON and invalid request bodies with 400", async () => {
    const app = createApp({ config: makeTestConfig(), logWriter: () => {} });

    const malformed = await request(app)
      .post("/v1/translate")
      .set("Content-Type", "application/json")
      .send('{"text": "broken');
    expect(malformed.status).toBe(400);
    expect(malformed.body.error.code).toBe("INVALID_JSON");

    const missingText = await request(app).post("/v1/translate").send({
      source_language: "vi",
      target_language: "zh-CN",
    });
    expect(missingText.status).toBe(400);
    expect(missingText.body.error.code).toBe("VALIDATION_ERROR");

    const extraField = await request(app).post("/v1/translate").send({
      text: "Xin chào",
      unexpected: true,
    });
    expect(extraField.status).toBe(400);
    expect(extraField.body.error.code).toBe("VALIDATION_ERROR");
  });

  it("returns 504 when provider times out", async () => {
    const slowProvider: TranslationProvider = {
      name: "slow-test",
      translate: (_input, signal) =>
        new Promise((_resolve, reject) => {
          signal.addEventListener("abort", () => {
            reject(new DOMException("Aborted", "AbortError"));
          });
        }),
    };

    const app = createApp({
      config: makeTestConfig({ PROVIDER_TIMEOUT_MS: "500" }),
      provider: slowProvider,
      logWriter: () => {},
    });

    const res = await request(app).post("/v1/translate").send({
      text: "Xin chào",
      source_language: "vi",
      target_language: "zh-CN",
    });

    expect(res.status).toBe(504);
    expect(res.body.success).toBe(false);
    expect(res.body.error.code).toBe("PROVIDER_TIMEOUT");
  });

  it("returns 502 when provider throws an unexpected failure", async () => {
    const failingProvider: TranslationProvider = {
      name: "failing-test",
      translate: async () => {
        throw new Error("Upstream connection reset");
      },
    };

    const app = createApp({
      config: makeTestConfig(),
      provider: failingProvider,
      logWriter: () => {},
    });

    const res = await request(app).post("/v1/translate").send({
      text: "Xin chào",
      source_language: "vi",
      target_language: "zh-CN",
    });

    expect(res.status).toBe(502);
    expect(res.body.success).toBe(false);
    expect(res.body.error.code).toBe("PROVIDER_UNAVAILABLE");
  });

  it("enforces per-IP rate limits with 429 and Retry-After header", async () => {
    let fakeTime = 1_700_000_000_000;
    const app = createApp({
      config: makeTestConfig({
        RATE_LIMIT_MAX_REQUESTS: "2",
        RATE_LIMIT_WINDOW_MS: "60000",
      }),
      logWriter: () => {},
      rateLimiterNow: () => fakeTime,
    });

    const r1 = await request(app).post("/v1/translate").send({ text: "Xin chào" });
    expect(r1.status).toBe(200);
    expect(r1.headers["x-ratelimit-remaining"]).toBe("1");

    const r2 = await request(app).post("/v1/translate").send({ text: "Xin chào" });
    expect(r2.status).toBe(200);
    expect(r2.headers["x-ratelimit-remaining"]).toBe("0");

    const r3 = await request(app).post("/v1/translate").send({ text: "Xin chào" });
    expect(r3.status).toBe(429);
    expect(r3.body.error.code).toBe("RATE_LIMIT_EXCEEDED");
    expect(r3.headers["retry-after"]).toBeDefined();

    // Advance past window -> allowed again
    fakeTime += 61_000;
    const r4 = await request(app).post("/v1/translate").send({ text: "Xin chào" });
    expect(r4.status).toBe(200);
  });

  it("never logs original user text or translated output in structured logs", async () => {
    const logs: StructuredLogRecord[] = [];
    const app = createApp({
      config: makeTestConfig(),
      logWriter: (record) => logs.push(record),
    });

    const secretPhrase = "Xin chào, bạn có muốn lập đội cùng tôi không?";
    const res = await request(app).post("/v1/translate").send({
      text: secretPhrase,
      source_language: "vi",
      target_language: "zh-CN",
    });

    expect(res.status).toBe(200);
    expect(logs.length).toBe(1);

    const serialized = JSON.stringify(logs[0]);
    expect(serialized).not.toContain(secretPhrase);
    expect(serialized).not.toContain("你好");
    expect(logs[0]?.textLength).toBe(secretPhrase.length);
    expect(logs[0]?.sourceLanguage).toBe("vi");
    expect(logs[0]?.targetLanguage).toBe("zh-CN");
  });
});
