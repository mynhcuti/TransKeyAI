import { describe, expect, it, vi } from "vitest";
import { buildApp } from "../../src/app.js";
import { loadConfig } from "../../src/config/env.js";
import type { FetchLike } from "../../src/providers/gemini-translation.provider.js";
import type { StructuredLogRecord } from "../../src/utils/logger.js";

function makeJsonResponse(body: unknown, status = 200, headers: Record<string, string> = {}): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "content-type": "application/json", ...headers },
  });
}

describe("Real AI provider integration via mocked HTTP", () => {
  it("POST /v1/translate works end-to-end with Gemini provider, logs token metadata only, and never leaks secrets or user text", async () => {
    const logs: StructuredLogRecord[] = [];
    const secretKey = "AIza-fake-gemini-integration-secret-key-999";
    const userText = "Tập trung đánh rồng nhé, đừng đi lẻ!";

    const fetchMock = vi.fn<FetchLike>(async () =>
      makeJsonResponse({
        candidates: [{ content: { parts: [{ text: "集中打龙，别单走！" }] } }],
        usageMetadata: {
          promptTokenCount: 110,
          candidatesTokenCount: 14,
          totalTokenCount: 124,
        },
      })
    );

    const app = buildApp({
      config: loadConfig({
        NODE_ENV: "test",
        TRANSLATION_PROVIDER: "gemini",
        GEMINI_API_KEY: secretKey,
        GEMINI_MODEL: "gemini-2.5-flash-lite",
        PROVIDER_MAX_RETRIES: "0",
      }),
      fetchFn: fetchMock,
      logWriter: (record) => logs.push(record),
    });

    try {
      const health = await app.inject({ method: "GET", url: "/health" });
      expect(health.statusCode).toBe(200);
      expect(health.json().provider_mode).toBe("configured");
      expect(health.json().translation_available).toBe(true);
      expect(JSON.stringify(health.json())).not.toContain(secretKey);

      const res = await app.inject({
        method: "POST",
        url: "/v1/translate",
        payload: {
          text: userText,
          source_language: "vi",
          target_language: "zh-CN",
          tone: "gaming",
        },
      });

      expect(res.statusCode).toBe(200);
      const body = res.json();
      expect(body).toMatchObject({
        success: true,
        translated_text: "集中打龙，别单走！",
        source_language: "vi",
        target_language: "zh-CN",
        provider: "gemini",
        is_mock: false,
      });
      expect(body.request_id).toBe(res.headers["x-request-id"]);

      const translateLog = logs.find((l) => l.route === "/v1/translate");
      expect(translateLog).toBeDefined();
      expect(translateLog?.provider).toBe("gemini");
      expect(translateLog?.promptTokens).toBe(110);
      expect(translateLog?.completionTokens).toBe(14);
      expect(translateLog?.totalTokens).toBe(124);

      const serialized = JSON.stringify(logs);
      expect(serialized).not.toContain(secretKey);
      expect(serialized).not.toContain(userText);
      expect(serialized).not.toContain("集中打龙");
    } finally {
      await app.close();
    }
  });

  it("POST /v1/translate works end-to-end with OpenAI-compatible provider for zh-TW and polite tone", async () => {
    const logs: StructuredLogRecord[] = [];
    const secretKey = "sk-fake-openai-compat-secret-888";

    const fetchMock = vi.fn<FetchLike>(async () =>
      makeJsonResponse({
        choices: [{ message: { content: "請問您現在方便嗎？" } }],
        usage: { prompt_tokens: 95, completion_tokens: 11, total_tokens: 106 },
      })
    );

    const app = buildApp({
      config: loadConfig({
        NODE_ENV: "test",
        TRANSLATION_PROVIDER: "openai-compatible",
        OPENAI_COMPATIBLE_API_KEY: secretKey,
        OPENAI_COMPATIBLE_BASE_URL: "https://api.deepseek.com/v1",
        OPENAI_COMPATIBLE_MODEL: "deepseek-chat",
        PROVIDER_MAX_RETRIES: "0",
      }),
      fetchFn: fetchMock,
      logWriter: (record) => logs.push(record),
    });

    try {
      const res = await app.inject({
        method: "POST",
        url: "/v1/translate",
        payload: {
          text: "Xin hỏi hiện tại bạn có tiện không?",
          source_language: "vi",
          target_language: "zh-TW",
          tone: "polite",
        },
      });

      expect(res.statusCode).toBe(200);
      expect(res.json()).toMatchObject({
        success: true,
        translated_text: "請問您現在方便嗎？",
        source_language: "vi",
        target_language: "zh-TW",
        provider: "openai-compatible",
        is_mock: false,
      });

      const serialized = JSON.stringify(logs);
      expect(serialized).not.toContain(secretKey);
      expect(serialized).not.toContain("Xin hỏi");
      expect(serialized).not.toContain("請問");
    } finally {
      await app.close();
    }
  });

  it("rejects invalid tone and unsupported language pair before calling AI provider", async () => {
    const fetchMock = vi.fn<FetchLike>();
    const app = buildApp({
      config: loadConfig({
        NODE_ENV: "test",
        TRANSLATION_PROVIDER: "gemini",
        GEMINI_API_KEY: "test-key",
        GEMINI_MODEL: "gemini-2.5-flash-lite",
        PROVIDER_MAX_RETRIES: "0",
      }),
      fetchFn: fetchMock,
      logWriter: () => {},
    });

    try {
      const badTone = await app.inject({
        method: "POST",
        url: "/v1/translate",
        payload: { text: "Xin chào", tone: "sarcastic" },
      });
      expect(badTone.statusCode).toBe(400);
      expect(badTone.json().error.code).toBe("VALIDATION_ERROR");

      const badLang = await app.inject({
        method: "POST",
        url: "/v1/translate",
        payload: { text: "Xin chào", source_language: "vi", target_language: "ko" },
      });
      expect(badLang.statusCode).toBe(400);
      expect(badLang.json().error.code).toBe("UNSUPPORTED_LANGUAGE_PAIR");

      // Upstream AI provider must NEVER be called for invalid requests
      expect(fetchMock).not.toHaveBeenCalled();
    } finally {
      await app.close();
    }
  });

  it("propagates provider timeout (504), rate limit (429), auth failure (502), and never falls back to mock", async () => {
    // 1. Timeout -> 504
    const timeoutApp = buildApp({
      config: loadConfig({
        NODE_ENV: "test",
        TRANSLATION_PROVIDER: "gemini",
        GEMINI_API_KEY: "test-key",
        GEMINI_MODEL: "gemini-2.5-flash-lite",
        GEMINI_TIMEOUT_MS: "100",
        PROVIDER_MAX_RETRIES: "0",
      }),
      fetchFn: (_url, init) =>
        new Promise((_resolve, reject) => {
          init?.signal?.addEventListener("abort", () => {
            reject(new DOMException("Aborted", "AbortError"));
          });
        }),
      logWriter: () => {},
    });

    try {
      const res = await timeoutApp.inject({
        method: "POST",
        url: "/v1/translate",
        payload: { text: "Xin chào" },
      });
      expect(res.statusCode).toBe(504);
      expect(res.json().success).toBe(false);
      expect(res.json().error.code).toBe("PROVIDER_TIMEOUT");
      expect(res.json().translated_text).toBeUndefined();
    } finally {
      await timeoutApp.close();
    }

    // 2. Upstream rate limit -> 429 + Retry-After
    const rateLimitApp = buildApp({
      config: loadConfig({
        NODE_ENV: "test",
        TRANSLATION_PROVIDER: "openai-compatible",
        OPENAI_COMPATIBLE_API_KEY: "sk-test",
        OPENAI_COMPATIBLE_BASE_URL: "https://api.openai.com/v1",
        OPENAI_COMPATIBLE_MODEL: "gpt-4o-mini",
        PROVIDER_MAX_RETRIES: "0",
      }),
      fetchFn: async () =>
        makeJsonResponse({ error: { message: "Too many upstream calls" } }, 429, {
          "retry-after": "12",
        }),
      logWriter: () => {},
    });

    try {
      const res = await rateLimitApp.inject({
        method: "POST",
        url: "/v1/translate",
        payload: { text: "Xin chào" },
      });
      expect(res.statusCode).toBe(429);
      expect(res.json().error.code).toBe("PROVIDER_RATE_LIMITED");
      expect(res.headers["retry-after"]).toBe("12");
      expect(res.json().translated_text).toBeUndefined();
    } finally {
      await rateLimitApp.close();
    }

    // 3. Invalid upstream API key -> 502 PROVIDER_AUTH_FAILED without leaking secret
    const authFailApp = buildApp({
      config: loadConfig({
        NODE_ENV: "test",
        TRANSLATION_PROVIDER: "gemini",
        GEMINI_API_KEY: "super-secret-invalid-key",
        GEMINI_MODEL: "gemini-2.5-flash-lite",
        PROVIDER_MAX_RETRIES: "0",
      }),
      fetchFn: async () =>
        makeJsonResponse({ error: { message: "Bad key super-secret-invalid-key" } }, 403),
      logWriter: () => {},
    });

    try {
      const res = await authFailApp.inject({
        method: "POST",
        url: "/v1/translate",
        payload: { text: "Xin chào" },
      });
      expect(res.statusCode).toBe(502);
      expect(res.json().error.code).toBe("PROVIDER_AUTH_FAILED");
      expect(JSON.stringify(res.json())).not.toContain("super-secret-invalid-key");
    } finally {
      await authFailApp.close();
    }
  });

  it("POST /v1/translate works end-to-end with Ollama provider without logging text or secrets", async () => {
    const logs: StructuredLogRecord[] = [];
    const userText = "Đợi tôi một chút nhé!";
    const fetchMock = vi.fn<FetchLike>(async () =>
      makeJsonResponse({
        message: { role: "assistant", content: "等我一下哦！" },
        prompt_eval_count: 64,
        eval_count: 8,
      })
    );

    const app = buildApp({
      config: loadConfig({
        NODE_ENV: "test",
        TRANSLATION_PROVIDER: "ollama",
        OLLAMA_BASE_URL: "http://127.0.0.1:11434",
        OLLAMA_MODEL: "qwen2.5:7b",
        PROVIDER_MAX_RETRIES: "0",
      }),
      fetchFn: fetchMock,
      logWriter: (record) => logs.push(record),
    });

    try {
      const res = await app.inject({
        method: "POST",
        url: "/v1/translate",
        payload: {
          text: userText,
          source_language: "vi",
          target_language: "zh-CN",
          tone: "casual",
        },
      });

      expect(res.statusCode).toBe(200);
      expect(res.json()).toMatchObject({
        success: true,
        translated_text: "等我一下哦！",
        source_language: "vi",
        target_language: "zh-CN",
        provider: "ollama",
        is_mock: false,
      });

      const translateLog = logs.find((l) => l.route === "/v1/translate");
      expect(translateLog?.provider).toBe("ollama");
      expect(translateLog?.promptTokens).toBe(64);
      expect(translateLog?.completionTokens).toBe(8);
      expect(translateLog?.totalTokens).toBe(72);

      const serialized = JSON.stringify(logs);
      expect(serialized).not.toContain(userText);
      expect(serialized).not.toContain("等我一下");
    } finally {
      await app.close();
    }
  });
});
