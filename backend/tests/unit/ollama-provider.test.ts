import { describe, expect, it, vi } from "vitest";
import type { FetchLike } from "../../src/providers/gemini-translation.provider.js";
import { OllamaTranslationProvider } from "../../src/providers/ollama-translation.provider.js";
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

describe("OllamaTranslationProvider", () => {
  it("calls /api/chat without Authorization header for local Ollama, ignores thinking, and extracts usage", async () => {
    const fetchMock = vi.fn<FetchLike>(async () =>
      makeJsonResponse({
        message: {
          role: "assistant",
          thinking: "Internal reasoning chain should be ignored.",
          content: "Translation: 集中打Boss",
        },
        prompt_eval_count: 80,
        eval_count: 10,
      })
    );

    const provider = new OllamaTranslationProvider({
      baseUrl: "http://127.0.0.1:11434/",
      model: "qwen2.5:7b",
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

    expect(result).toEqual({
      translatedText: "集中打Boss",
      provider: "ollama",
      isMock: false,
      usage: {
        promptTokens: 80,
        completionTokens: 10,
        totalTokens: 90,
      },
    });

    const [url, init] = fetchMock.mock.calls[0] ?? [];
    expect(url).toBe("http://127.0.0.1:11434/api/chat");
    const headers = init?.headers as Record<string, string>;
    expect(headers.Authorization).toBeUndefined();

    const payload = JSON.parse(String(init?.body)) as {
      model: string;
      stream: boolean;
      think: boolean;
      keep_alive?: string;
      messages: Array<{ role: string; content: string }>;
      options: { temperature: number; num_predict: number; num_ctx: number };
    };
    expect(payload.model).toBe("qwen2.5:7b");
    expect(payload.stream).toBe(false);
    expect(payload.think).toBe(false);
    expect(payload.keep_alive).toBeUndefined();
    expect(payload.options.temperature).toBe(0.2);
    expect(payload.options.num_predict).toBe(512);
    expect(payload.options.num_ctx).toBe(2048);
    expect(payload.messages).toHaveLength(2);
    expect(payload.messages[0]?.role).toBe("system");
    expect(payload.messages[1]?.role).toBe("user");
  });

  it("forwards explicit numCtx and keepAlive options to Ollama /api/chat", async () => {
    const fetchMock = vi.fn<FetchLike>(async () =>
      makeJsonResponse({
        message: { role: "assistant", content: "快打龍" },
      })
    );

    const provider = new OllamaTranslationProvider({
      baseUrl: "http://127.0.0.1:11434",
      model: "qwen2.5:7b",
      maxOutputTokens: 256,
      numCtx: 1024,
      keepAlive: "10m",
      retryPolicy: FAST_RETRY,
      fetchFn: fetchMock,
    });

    await provider.translate(
      { text: "Đánh rồng nhanh", sourceLanguage: "vi", targetLanguage: "zh-TW", tone: "gaming" },
      new AbortController().signal
    );

    const [, init] = fetchMock.mock.calls[0] ?? [];
    const payload = JSON.parse(String(init?.body)) as {
      think: boolean;
      keep_alive?: string;
      options: { num_ctx: number; num_predict: number };
    };
    expect(payload.think).toBe(false);
    expect(payload.keep_alive).toBe("10m");
    expect(payload.options.num_ctx).toBe(1024);
    expect(payload.options.num_predict).toBe(256);
  });

  it("attaches Bearer Authorization header when OLLAMA_API_KEY is configured for remote/cloud Ollama", async () => {
    const fetchMock = vi.fn<FetchLike>(async () =>
      makeJsonResponse({
        message: { role: "assistant", content: "你好，你好嗎？" },
      })
    );

    const provider = new OllamaTranslationProvider({
      baseUrl: "https://ollama.example-host.dev",
      model: "qwen2.5:14b",
      apiKey: "ollama-remote-secret",
      maxOutputTokens: 512,
      retryPolicy: FAST_RETRY,
      fetchFn: fetchMock,
    });

    const result = await provider.translate(
      {
        text: "Xin chào, bạn khỏe không?",
        sourceLanguage: "vi",
        targetLanguage: "zh-TW",
        tone: "natural",
      },
      new AbortController().signal
    );

    expect(result.translatedText).toBe("你好，你好嗎？");
    const [, init] = fetchMock.mock.calls[0] ?? [];
    const headers = init?.headers as Record<string, string>;
    expect(headers.Authorization).toBe("Bearer ollama-remote-secret");
  });

  it("retries transient 503 errors and maps 404 model-not-found / empty / invalid JSON cleanly", async () => {
    const retryFetch = vi
      .fn<FetchLike>()
      .mockResolvedValueOnce(makeJsonResponse({ error: "loading model" }, 503))
      .mockResolvedValueOnce(makeJsonResponse({ message: { content: "等一下" } }));

    const retryProvider = new OllamaTranslationProvider({
      baseUrl: "http://127.0.0.1:11434",
      model: "qwen2.5:7b",
      maxOutputTokens: 512,
      retryPolicy: FAST_RETRY,
      fetchFn: retryFetch,
    });

    const recovered = await retryProvider.translate(
      { text: "Đợi chút", sourceLanguage: "vi", targetLanguage: "zh-CN", tone: "casual" },
      new AbortController().signal
    );
    expect(recovered.translatedText).toBe("等一下");
    expect(retryFetch).toHaveBeenCalledTimes(2);

    const notFoundFetch = vi.fn<FetchLike>(async () =>
      makeJsonResponse({ error: "model 'missing' not found" }, 404)
    );
    const notFoundProvider = new OllamaTranslationProvider({
      baseUrl: "http://127.0.0.1:11434",
      model: "missing",
      maxOutputTokens: 512,
      retryPolicy: FAST_RETRY,
      fetchFn: notFoundFetch,
    });

    await expect(
      notFoundProvider.translate(
        { text: "Xin chào", sourceLanguage: "vi", targetLanguage: "zh-CN", tone: "natural" },
        new AbortController().signal
      )
    ).rejects.toMatchObject({ statusCode: 502, code: "PROVIDER_ERROR" });
    expect(notFoundFetch).toHaveBeenCalledTimes(1);

    const badPayloadProvider = new OllamaTranslationProvider({
      baseUrl: "http://127.0.0.1:11434",
      model: "qwen2.5:7b",
      maxOutputTokens: 512,
      retryPolicy: FAST_RETRY,
      fetchFn: async () => makeJsonResponse({ unexpected: true }),
    });
    try {
      await badPayloadProvider.translate(
        { text: "Xin chào", sourceLanguage: "vi", targetLanguage: "zh-CN", tone: "natural" },
        new AbortController().signal
      );
      expect.fail("Expected INVALID_PROVIDER_RESPONSE");
    } catch (err) {
      expect(err).toBeInstanceOf(AppError);
      expect((err as AppError).code).toBe("INVALID_PROVIDER_RESPONSE");
    }
  });

  it("rejects empty constructor model", () => {
    expect(
      () =>
        new OllamaTranslationProvider({
          baseUrl: "http://127.0.0.1:11434",
          model: "",
          maxOutputTokens: 512,
          retryPolicy: FAST_RETRY,
        })
    ).toThrow(/model/);
  });
});
