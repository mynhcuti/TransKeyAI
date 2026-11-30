import { describe, expect, it, vi } from "vitest";
import {
  GeminiTranslationProvider,
  type FetchLike,
} from "../../src/providers/gemini-translation.provider.js";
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

describe("GeminiTranslationProvider", () => {
  it("constructs official generateContent request with x-goog-api-key header and parses response + usage", async () => {
    const fetchMock = vi.fn<FetchLike>(async () =>
      makeJsonResponse({
        candidates: [
          {
            content: {
              parts: [
                { thought: true, text: "internal reasoning should be ignored" },
                { text: "Translation: 你好，你想和我组队吗？" },
              ],
            },
          },
        ],
        usageMetadata: {
          promptTokenCount: 42,
          candidatesTokenCount: 12,
          totalTokenCount: 54,
        },
      })
    );

    const provider = new GeminiTranslationProvider({
      apiKey: "gemini-secret-test-key",
      model: "gemini-2.5-flash-lite",
      baseUrl: "https://generativelanguage.googleapis.com/v1beta/",
      maxOutputTokens: 512,
      retryPolicy: FAST_RETRY,
      fetchFn: fetchMock,
    });

    const result = await provider.translate(
      {
        text: "Xin chào, bạn có muốn lập đội cùng tôi không?",
        sourceLanguage: "vi",
        targetLanguage: "zh-CN",
        tone: "natural",
      },
      new AbortController().signal
    );

    expect(result).toEqual({
      translatedText: "你好，你想和我组队吗？",
      provider: "gemini",
      isMock: false,
      usage: {
        promptTokens: 42,
        completionTokens: 12,
        totalTokens: 54,
      },
    });

    expect(fetchMock).toHaveBeenCalledTimes(1);
    const [url, init] = fetchMock.mock.calls[0] ?? [];
    expect(url).toBe(
      "https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash-lite:generateContent"
    );
    expect(String(url)).not.toContain("gemini-secret-test-key");
    const headers = init?.headers as Record<string, string>;
    expect(headers["x-goog-api-key"]).toBe("gemini-secret-test-key");

    const parsedBody = JSON.parse(String(init?.body)) as {
      systemInstruction: { parts: Array<{ text: string }> };
      contents: Array<{ role: string; parts: Array<{ text: string }> }>;
      generationConfig: { temperature: number; maxOutputTokens: number };
    };
    expect(parsedBody.generationConfig.maxOutputTokens).toBe(512);
    expect(parsedBody.generationConfig.temperature).toBe(0.2);
    expect(parsedBody.contents[0]?.parts[0]?.text).toContain("<source_text>");
  });

  it("retries transient 503 errors within bounded limit and succeeds when upstream recovers", async () => {
    const fetchMock = vi
      .fn<FetchLike>()
      .mockResolvedValueOnce(makeJsonResponse({ error: { message: "overloaded" } }, 503))
      .mockResolvedValueOnce(
        makeJsonResponse({
          candidates: [{ content: { parts: [{ text: "集中打Boss" }] } }],
        })
      );

    const provider = new GeminiTranslationProvider({
      apiKey: "gemini-secret-test-key",
      model: "gemini-2.5-flash-lite",
      baseUrl: "https://generativelanguage.googleapis.com/v1beta",
      maxOutputTokens: 512,
      retryPolicy: FAST_RETRY,
      fetchFn: fetchMock,
    });

    const result = await provider.translate(
      {
        text: "Tập trung đánh boss",
        sourceLanguage: "vi",
        targetLanguage: "zh-CN",
        tone: "gaming",
      },
      new AbortController().signal
    );

    expect(result.translatedText).toBe("集中打Boss");
    expect(fetchMock).toHaveBeenCalledTimes(2);
  });

  it("does NOT retry 401/403 auth errors or quota exhaustion and never leaks API keys", async () => {
    const authFetch = vi.fn<FetchLike>(async () =>
      makeJsonResponse({ error: { message: "API key invalid: gemini-secret-test-key" } }, 401)
    );
    const provider = new GeminiTranslationProvider({
      apiKey: "gemini-secret-test-key",
      model: "gemini-2.5-flash-lite",
      baseUrl: "https://generativelanguage.googleapis.com/v1beta",
      maxOutputTokens: 512,
      retryPolicy: FAST_RETRY,
      fetchFn: authFetch,
    });

    try {
      await provider.translate(
        { text: "Xin chào", sourceLanguage: "vi", targetLanguage: "zh-CN", tone: "natural" },
        new AbortController().signal
      );
      expect.fail("Expected PROVIDER_AUTH_FAILED");
    } catch (err) {
      expect(err).toBeInstanceOf(AppError);
      expect((err as AppError).code).toBe("PROVIDER_AUTH_FAILED");
      expect((err as AppError).message).not.toContain("gemini-secret-test-key");
    }
    expect(authFetch).toHaveBeenCalledTimes(1);

    const quotaFetch = vi.fn<FetchLike>(async () =>
      makeJsonResponse({ error: { message: "You exceeded your current quota" } }, 429)
    );
    const quotaProvider = new GeminiTranslationProvider({
      apiKey: "gemini-secret-test-key",
      model: "gemini-2.5-flash-lite",
      baseUrl: "https://generativelanguage.googleapis.com/v1beta",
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

  it("maps invalid JSON, missing candidates, and empty text cleanly", async () => {
    const invalidJsonProvider = new GeminiTranslationProvider({
      apiKey: "k",
      model: "m",
      baseUrl: "https://generativelanguage.googleapis.com/v1beta",
      maxOutputTokens: 512,
      retryPolicy: FAST_RETRY,
      fetchFn: async () => new Response("not-json", { status: 200 }),
    });
    await expect(
      invalidJsonProvider.translate(
        { text: "Xin chào", sourceLanguage: "vi", targetLanguage: "zh-CN", tone: "natural" },
        new AbortController().signal
      )
    ).rejects.toMatchObject({ statusCode: 502, code: "INVALID_PROVIDER_RESPONSE" });

    const emptyProvider = new GeminiTranslationProvider({
      apiKey: "k",
      model: "m",
      baseUrl: "https://generativelanguage.googleapis.com/v1beta",
      maxOutputTokens: 512,
      retryPolicy: FAST_RETRY,
      fetchFn: async () => makeJsonResponse({ candidates: [{ content: { parts: [{ text: "   " }] } }] }),
    });
    await expect(
      emptyProvider.translate(
        { text: "Xin chào", sourceLanguage: "vi", targetLanguage: "zh-CN", tone: "natural" },
        new AbortController().signal
      )
    ).rejects.toMatchObject({ statusCode: 502, code: "EMPTY_PROVIDER_RESPONSE" });
  });

  it("rejects empty constructor config", () => {
    expect(
      () =>
        new GeminiTranslationProvider({
          apiKey: "",
          model: "m",
          baseUrl: "https://generativelanguage.googleapis.com/v1beta",
          maxOutputTokens: 512,
          retryPolicy: FAST_RETRY,
        })
    ).toThrow(/apiKey/);
  });
});
