import { createHash, randomBytes } from "node:crypto";
import { describe, expect, it } from "vitest";
import { buildApp } from "../../src/app.js";
import { loadConfig } from "../../src/config/env.js";
import type { TranslationProvider } from "../../src/providers/translation-provider.interface.js";
import type { StructuredLogRecord } from "../../src/utils/logger.js";

const TEST_SECRET = "transkey-test-secret-with-more-than-32-chars-001";

function makeConfig(overrides: Record<string, string> = {}) {
  return loadConfig({
    NODE_ENV: "test",
    TRANSLATION_PROVIDER: "mock",
    TRANSLATION_MAX_INPUT_LENGTH: "200",
    TRANSLATION_TIMEOUT_MS: "250",
    MAX_BODY_BYTES: "4096",
    RATE_LIMIT_MAX: "10",
    RATE_LIMIT_WINDOW_MS: "60000",
    AUTH_MODE: "disabled",
    LOG_LEVEL: "info",
    ...overrides,
  });
}

describe("POST /v1/translate integration", () => {
  it("translates valid Vietnamese to Simplified Chinese using MockTranslationProvider", async () => {
    const logs: StructuredLogRecord[] = [];
    const app = buildApp({
      config: makeConfig(),
      logWriter: (record) => logs.push(record),
    });

    try {
      const res = await app.inject({
        method: "POST",
        url: "/v1/translate",
        payload: {
          text: "Xin chào, bạn có muốn lập đội cùng tôi không?",
          source_language: "vi",
          target_language: "zh-CN",
          tone: "natural",
        },
      });

      expect(res.statusCode).toBe(200);
      const body = res.json();
      expect(body.success).toBe(true);
      expect(body.translated_text).toBe("你好，你想和我组队吗？");
      expect(body.source_language).toBe("vi");
      expect(body.target_language).toBe("zh-CN");
      expect(body.provider).toBe("mock");
      expect(body.is_mock).toBe(true);
      expect(body.request_id).toBe(res.headers["x-request-id"]);

      // Verify structured log NEVER contains user text or translation
      expect(logs).toHaveLength(1);
      const serializedLog = JSON.stringify(logs[0]);
      expect(serializedLog).not.toContain("Xin chào");
      expect(serializedLog).not.toContain("你好");
      expect(logs[0]?.textLength).toBe("Xin chào, bạn có muốn lập đội cùng tôi không?".length);
      expect(logs[0]?.sourceLanguage).toBe("vi");
      expect(logs[0]?.targetLanguage).toBe("zh-CN");
    } finally {
      await app.close();
    }
  });

  it("rejects empty and whitespace-only input with 400 VALIDATION_ERROR", async () => {
    const app = buildApp({ config: makeConfig(), logWriter: () => {} });
    try {
      const res = await app.inject({
        method: "POST",
        url: "/v1/translate",
        payload: { text: "   \n\t ", source_language: "vi", target_language: "zh-CN" },
      });

      expect(res.statusCode).toBe(400);
      expect(res.json().success).toBe(false);
      expect(res.json().error.code).toBe("VALIDATION_ERROR");
      expect(res.json().request_id).toBe(res.headers["x-request-id"]);
    } finally {
      await app.close();
    }
  });

  it("rejects excessively long input without truncation (400) and oversized body (413)", async () => {
    const app = buildApp({
      config: makeConfig({ TRANSLATION_MAX_INPUT_LENGTH: "50", MAX_BODY_BYTES: "1024" }),
      logWriter: () => {},
    });

    try {
      const longTextRes = await app.inject({
        method: "POST",
        url: "/v1/translate",
        payload: { text: "a".repeat(80), source_language: "vi", target_language: "zh-CN" },
      });
      expect(longTextRes.statusCode).toBe(400);
      expect(longTextRes.json().error.code).toBe("VALIDATION_ERROR");

      const hugeBodyRes = await app.inject({
        method: "POST",
        url: "/v1/translate",
        headers: { "content-type": "application/json" },
        payload: JSON.stringify({ text: "x".repeat(2048) }),
      });
      expect(hugeBodyRes.statusCode).toBe(413);
      expect(hugeBodyRes.json().error.code).toBe("PAYLOAD_TOO_LARGE");
      expect(hugeBodyRes.json().request_id).toBeTruthy();
    } finally {
      await app.close();
    }
  });

  it("rejects unsupported language pairs with 400 UNSUPPORTED_LANGUAGE_PAIR", async () => {
    const app = buildApp({ config: makeConfig(), logWriter: () => {} });
    try {
      const reverseRes = await app.inject({
        method: "POST",
        url: "/v1/translate",
        payload: { text: "你好", source_language: "zh-CN", target_language: "vi" },
      });
      expect(reverseRes.statusCode).toBe(400);
      expect(reverseRes.json().error.code).toBe("UNSUPPORTED_LANGUAGE_PAIR");

      const unknownTargetRes = await app.inject({
        method: "POST",
        url: "/v1/translate",
        payload: { text: "Xin chào", source_language: "vi", target_language: "xx" },
      });
      expect(unknownTargetRes.statusCode).toBe(400);
      expect(unknownTargetRes.json().error.code).toBe("UNSUPPORTED_LANGUAGE_PAIR");

      const englishTargetRes = await app.inject({
        method: "POST",
        url: "/v1/translate",
        payload: { text: "Xin chào", source_language: "vi", target_language: "en", tone: "natural" },
      });
      expect(englishTargetRes.statusCode).toBe(200);
      expect(englishTargetRes.json().target_language).toBe("en");
      expect(englishTargetRes.json().translated_text).toBe("Hello");
    } finally {
      await app.close();
    }
  });

  it("rejects invalid JSON (400 INVALID_JSON) and unknown fields (400 VALIDATION_ERROR)", async () => {
    const app = buildApp({ config: makeConfig(), logWriter: () => {} });
    try {
      const malformedRes = await app.inject({
        method: "POST",
        url: "/v1/translate",
        headers: { "content-type": "application/json" },
        payload: '{"text": "broken',
      });
      expect(malformedRes.statusCode).toBe(400);
      expect(malformedRes.json().error.code).toBe("INVALID_JSON");

      const arbitraryProviderRes = await app.inject({
        method: "POST",
        url: "/v1/translate",
        payload: { text: "Xin chào", provider: "gemini" },
      });
      expect(arbitraryProviderRes.statusCode).toBe(400);
      expect(arbitraryProviderRes.json().error.code).toBe("VALIDATION_ERROR");
    } finally {
      await app.close();
    }
  });

  it("enforces bearer authentication when AUTH_MODE=bearer without logging credentials", async () => {
    const logs: StructuredLogRecord[] = [];
    const app = buildApp({
      config: makeConfig({
        AUTH_MODE: "bearer",
        BACKEND_API_SECRET: TEST_SECRET,
      }),
      logWriter: (record) => logs.push(record),
    });

    try {
      const missingRes = await app.inject({
        method: "POST",
        url: "/v1/translate",
        payload: { text: "Xin chào" },
      });
      expect(missingRes.statusCode).toBe(401);
      expect(missingRes.json().error.code).toBe("AUTHENTICATION_REQUIRED");

      const wrongRes = await app.inject({
        method: "POST",
        url: "/v1/translate",
        headers: { authorization: "Bearer wrong-secret-token" },
        payload: { text: "Xin chào" },
      });
      expect(wrongRes.statusCode).toBe(401);
      expect(wrongRes.json().error.code).toBe("INVALID_AUTHENTICATION");

      const validRes = await app.inject({
        method: "POST",
        url: "/v1/translate",
        headers: { authorization: `Bearer ${TEST_SECRET}` },
        payload: { text: "Xin chào" },
      });
      expect(validRes.statusCode).toBe(200);
      expect(validRes.json().translated_text).toBe("你好");

      const allLogs = JSON.stringify(logs);
      expect(allLogs).not.toContain(TEST_SECRET);
      expect(allLogs).not.toContain("wrong-secret-token");
    } finally {
      await app.close();
    }
  });

  it("enforces rate limiting with 429 and Retry-After and ignores spoofed X-Forwarded-For", async () => {
    let fakeTime = 1_700_000_000_000;
    const app = buildApp({
      config: makeConfig({
        RATE_LIMIT_MAX: "2",
        RATE_LIMIT_WINDOW_MS: "60000",
        TRUST_PROXY: "false",
      }),
      logWriter: () => {},
      rateLimiterNow: () => fakeTime,
    });

    try {
      const r1 = await app.inject({
        method: "POST",
        url: "/v1/translate",
        headers: { "x-forwarded-for": "198.51.100.1" },
        payload: { text: "Xin chào" },
      });
      expect(r1.statusCode).toBe(200);
      expect(r1.headers["x-ratelimit-remaining"]).toBe("1");

      const r2 = await app.inject({
        method: "POST",
        url: "/v1/translate",
        headers: { "x-forwarded-for": "198.51.100.2" },
        payload: { text: "Xin chào" },
      });
      expect(r2.statusCode).toBe(200);
      expect(r2.headers["x-ratelimit-remaining"]).toBe("0");

      // Different X-Forwarded-For header still hits the same socket rate-limit bucket
      const r3 = await app.inject({
        method: "POST",
        url: "/v1/translate",
        headers: { "x-forwarded-for": "198.51.100.3" },
        payload: { text: "Xin chào" },
      });
      expect(r3.statusCode).toBe(429);
      expect(r3.json().error.code).toBe("RATE_LIMIT_EXCEEDED");
      expect(r3.headers["retry-after"]).toBeDefined();

      // Advance window -> allowed again
      fakeTime += 61_000;
      const r4 = await app.inject({
        method: "POST",
        url: "/v1/translate",
        payload: { text: "Xin chào" },
      });
      expect(r4.statusCode).toBe(200);
    } finally {
      await app.close();
    }
  });

  it("returns 503 TRANSLATION_SERVICE_UNAVAILABLE when provider is unconfigured (none)", async () => {
    const app = buildApp({
      config: makeConfig({ TRANSLATION_PROVIDER: "none" }),
      logWriter: () => {},
    });

    try {
      const res = await app.inject({
        method: "POST",
        url: "/v1/translate",
        payload: { text: "Xin chào" },
      });
      expect(res.statusCode).toBe(503);
      expect(res.json().success).toBe(false);
      expect(res.json().error.code).toBe("TRANSLATION_SERVICE_UNAVAILABLE");
    } finally {
      await app.close();
    }
  });

  it("returns 504 PROVIDER_TIMEOUT when provider exceeds timeout", async () => {
    const slowProvider: TranslationProvider = {
      name: "slow-mock",
      isMock: true,
      isAvailable: true,
      translate: (_input, signal) =>
        new Promise((_resolve, reject) => {
          signal.addEventListener("abort", () => {
            reject(new DOMException("Aborted", "AbortError"));
          });
        }),
    };

    const app = buildApp({
      config: makeConfig({ TRANSLATION_TIMEOUT_MS: "100" }),
      provider: slowProvider,
      logWriter: () => {},
    });

    try {
      const res = await app.inject({
        method: "POST",
        url: "/v1/translate",
        payload: { text: "Xin chào" },
      });
      expect(res.statusCode).toBe(504);
      expect(res.json().error.code).toBe("PROVIDER_TIMEOUT");
    } finally {
      await app.close();
    }
  });

  it("handles unexpected internal errors safely without exposing stack traces and returns 404 for unknown routes", async () => {
    const crashingAuthenticator = {
      mode: "broken",
      authenticate() {
        throw new Error("Unexpected internal DB/key path /var/private/secret.key");
      },
    };

    const app = buildApp({
      config: makeConfig(),
      authenticator: crashingAuthenticator,
      logWriter: () => {},
    });

    try {
      const errRes = await app.inject({
        method: "POST",
        url: "/v1/translate",
        payload: { text: "Xin chào" },
      });
      expect(errRes.statusCode).toBe(500);
      expect(errRes.json().error.code).toBe("INTERNAL_SERVER_ERROR");
      expect(JSON.stringify(errRes.json())).not.toContain("/var/private/secret.key");
      expect(JSON.stringify(errRes.json())).not.toContain("Error:");

      const notFoundRes = await app.inject({
        method: "GET",
        url: "/v1/does-not-exist",
      });
      expect(notFoundRes.statusCode).toBe(404);
      expect(notFoundRes.json().error.code).toBe("NOT_FOUND");
      expect(notFoundRes.json().request_id).toBe(notFoundRes.headers["x-request-id"]);
    } finally {
      await app.close();
    }
  });
});

describe("private mobile sessions", () => {
  it("accepts only provisioned, unexpired device tokens and never logs them", async () => {
    const token = "tk_" + randomBytes(32).toString("base64url");
    const digest = createHash("sha256").update(token).digest("hex");
    for (const seconds of [300, -5]) {
      const logs: StructuredLogRecord[] = [];
      const app = buildApp({
        config: makeConfig({
          AUTH_MODE: "bearer", BACKEND_API_SECRET: TEST_SECRET,
          MOBILE_SESSIONS: digest + ":" + (Math.floor(Date.now() / 1000) + seconds),
        }),
        logWriter: record => logs.push(record),
      });
      try {
        const res = await app.inject({
          method: "POST", url: "/v1/translate", payload: { text: "Xin chào" },
          headers: { authorization: "Bearer " + token },
        });
        expect(res.statusCode).toBe(seconds > 0 ? 200 : 401);
        expect(JSON.stringify(logs)).not.toContain(token);
      } finally {
        await app.close();
      }
    }
  });

  it("rejects malformed session entries", () => {
    expect(() => makeConfig({ MOBILE_SESSIONS: "broken" })).toThrow(/MOBILE_SESSIONS/);
  });

  it("allows keyless translation with rate limiting when AUTH_MODE=public", async () => {
    const app = buildApp({
      config: makeConfig({ AUTH_MODE: "public", RATE_LIMIT_MAX: "1", RATE_LIMIT_WINDOW_MS: "60000" }),
      logWriter: () => {},
    });
    try {
      const ok = await app.inject({
        method: "POST",
        url: "/v1/translate",
        payload: { text: "Xin chào" },
      });
      expect(ok.statusCode).toBe(200);
      expect(ok.json().success).toBe(true);

      const limited = await app.inject({
        method: "POST",
        url: "/v1/translate",
        payload: { text: "Xin chào" },
      });
      expect(limited.statusCode).toBe(429);
      expect(limited.json().error.code).toBe("RATE_LIMIT_EXCEEDED");
    } finally {
      await app.close();
    }
  });
});
