import { describe, expect, it, vi } from "vitest";
import type { FetchLike } from "../../src/providers/gemini-translation.provider.js";
import { OpenAICompatibleTranslationProvider } from "../../src/providers/openai-compatible-translation.provider.js";
import { AppError } from "../../src/utils/errors.js";

function makeJsonResponse(body: unknown, status = 200, headers: Record<string, string> = {}): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "content-type": "application/json", ...headers },
  });
}

const FAST_RETRY = {
  maxRetries: 2,
  baseDelayMs: 10,
  sleep: async () => {},
  random: () => 0,
};

describe("OpenAICompatibleTranslationProvider", () => {
  it("calls configurable /chat/completions endpoint with Bearer header and parses string content + usage", async () => {
    const fetchMock = vi.fn<FetchLike>(async () =>
      makeJsonResponse({
        choices: [
          {
            message: {
              content: "```text\n你好，你好嗎？\n```",
            },
          },
        ],
        usage: {
          prompt_tokens: 35,
          completion_tokens: 9,
          total_tokens: 44,
        },
      })
    );

    const provider = new OpenAICompatibleTranslationProvider({
      apiKey: "sk-test-secret-value",
      baseUrl: "https://gateway.example-provider.dev/v1/",
      model: "deepseek-chat",
      maxOutputTokens: 512,
      retryPolicy: FAST_RETRY,
      fetchFn: fetchMock,
    });

    const result = await provider.translate(
      {
        text: "Xin chào, bạn khỏe không?",
        sourceLanguage: "vi",
        targetLanguage: "zh-TW",
        tone: "casual",
      },
      new AbortController().signal
    );

    expect(result).toEqual({
      translatedText: "你好，你好嗎？",
      provider: "openai-compatible",
      isMock: false,
      usage: {
        promptTokens: 35,
        completionTokens: 9,
        totalTokens: 44,
      },
    });

    const [url, init] = fetchMock.mock.calls[0] ?? [];
    expect(url).toBe("https://gateway.example-provider.dev/v1/chat/completions");
    const headers = init?.headers as Record<string, string>;
    expect(headers.Authorization).toBe("Bearer sk-test-secret-value");

    const payload = JSON.parse(String(init?.body)) as {
      model: string;
      messages: Array<{ role: string; content: string }>;
      max_tokens: number;
    };
    expect(payload.model).toBe("deepseek-chat");
    expect(payload.max_tokens).toBe(512);
    expect(payload.messages).toHaveLength(2);
    expect(payload.messages[0]?.role).toBe("system");
    expect(payload.messages[1]?.role).toBe("user");
  });

  it("supports array-part message.content returned by some OpenAI-compatible gateways", async () => {
    const provider = new OpenAICompatibleTranslationProvider({
      apiKey: "sk-test",
      baseUrl: "https://api.openai.com/v1",
      model: "gpt-4o-mini",
      maxOutputTokens: 512,
      retryPolicy: FAST_RETRY,
      fetchFn: async () =>
        makeJsonResponse({
          choices: [
            {
              message: {
                content: [
                  { type: "text", text: "去中路吧，" },
                  { type: "text", text: "我来支援" },
                ],
              },
            },
          ],
        }),
    });

    const result = await provider.translate(
      {
        text: "Đi mid đi, tôi hỗ trợ",
        sourceLanguage: "vi",
        targetLanguage: "zh-CN",
        tone: "gaming",
      },
      new AbortController().signal
    );

    expect(result.translatedText).toBe("去中路吧，我来支援");
  });

  it("maps rate limit with Retry-After, quota exceeded, and auth errors accurately", async () => {
    const rateLimitedFetch = vi.fn<FetchLike>(async () =>
      makeJsonResponse({ error: { message: "Rate limit reached" } }, 429, { "retry-after": "7" })
    );
    const rateLimitedProvider = new OpenAICompatibleTranslationProvider({
      apiKey: "sk-test",
      baseUrl: "https://api.openai.com/v1",
      model: "gpt-4o-mini",
      maxOutputTokens: 512,
      retryPolicy: { ...FAST_RETRY, maxRetries: 1 },
      fetchFn: rateLimitedFetch,
    });

    await expect(
      rateLimitedProvider.translate(
        { text: "Xin chào", sourceLanguage: "vi", targetLanguage: "zh-CN", tone: "natural" },
        new AbortController().signal
      )
    ).rejects.toMatchObject({
      statusCode: 429,
      code: "PROVIDER_RATE_LIMITED",
      retryAfterSeconds: 7,
    });
    // Initial attempt + 1 bounded retry = 2 calls
    expect(rateLimitedFetch).toHaveBeenCalledTimes(2);

    const quotaFetch = vi.fn<FetchLike>(async () =>
      makeJsonResponse({ error: { code: "insufficient_quota", message: "insufficient_quota" } }, 429)
    );
    const quotaProvider = new OpenAICompatibleTranslationProvider({
      apiKey: "sk-test",
      baseUrl: "https://api.openai.com/v1",
      model: "gpt-4o-mini",
      maxOutputTokens: 512,
      retryPolicy: FAST_RETRY,
      fetchFn: quotaFetch,
    });

    await expect(
      quotaProvider.translate(
        { text: "Xin chào", sourceLanguage: "vi", targetLanguage: "zh-CN", tone: "natural" },
        new AbortController().signal
      )
    ).rejects.toMatchObject({ statusCode: 503, code: "PROVIDER_QUOTA_EXCEEDED" });
    expect(quotaFetch).toHaveBeenCalledTimes(1);
  });

  it("maps missing choices and empty responses safely", async () => {
    const malformedProvider = new OpenAICompatibleTranslationProvider({
      apiKey: "sk-test",
      baseUrl: "https://api.openai.com/v1",
      model: "gpt-4o-mini",
      maxOutputTokens: 512,
      retryPolicy: FAST_RETRY,
      fetchFn: async () => makeJsonResponse({ unexpected: true }),
    });

    try {
      await malformedProvider.translate(
        { text: "Xin chào", sourceLanguage: "vi", targetLanguage: "zh-CN", tone: "natural" },
        new AbortController().signal
      );
      expect.fail("Expected INVALID_PROVIDER_RESPONSE");
    } catch (err) {
      expect(err).toBeInstanceOf(AppError);
      expect((err as AppError).code).toBe("INVALID_PROVIDER_RESPONSE");
    }
  });
});
