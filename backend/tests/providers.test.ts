import { describe, expect, it, vi } from "vitest";
import { loadConfig } from "../src/config/env.js";
import { GeminiProvider } from "../src/providers/GeminiProvider.js";
import { OpenAICompatibleProvider } from "../src/providers/OpenAICompatibleProvider.js";
import { AppError } from "../src/types/translation.js";

describe("AI Translation Providers", () => {
  it("GeminiProvider sends key via header and extracts sanitized Chinese output", async () => {
    const mockFetch = vi.fn<typeof fetch>(async (url, init) => {
      const urlString = String(url);
      expect(urlString).toBe(
        "https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent"
      );
      // Key must NOT be leaked in query parameters
      expect(urlString).not.toContain("test-gemini-key");

      const headers = init?.headers as Record<string, string>;
      expect(headers["x-goog-api-key"]).toBe("test-gemini-key");

      const payload = JSON.parse(String(init?.body)) as {
        systemInstruction: { parts: Array<{ text: string }> };
        contents: Array<{ parts: Array<{ text: string }> }>;
      };
      expect(payload.systemInstruction.parts[0]?.text).toContain("Simplified Chinese");
      expect(payload.contents[0]?.parts[0]?.text).toBe("Tập trung đánh boss");

      return new Response(
        JSON.stringify({
          candidates: [
            {
              content: {
                parts: [{ text: '"集中打Boss"' }],
              },
            },
          ],
        }),
        { status: 200, headers: { "Content-Type": "application/json" } }
      );
    });

    const provider = new GeminiProvider({
      apiKey: "test-gemini-key",
      model: "gemini-2.5-flash",
      baseUrl: "https://generativelanguage.googleapis.com/v1beta",
      fetchImpl: mockFetch,
    });

    const controller = new AbortController();
    const result = await provider.translate(
      {
        text: "Tập trung đánh boss",
        sourceLanguage: "vi",
        targetLanguage: "zh-CN",
        tone: "gaming",
      },
      controller.signal
    );

    expect(result).toBe("集中打Boss");
    expect(mockFetch).toHaveBeenCalledTimes(1);
  });

  it("OpenAICompatibleProvider sends Bearer auth and returns clean translation", async () => {
    const mockFetch = vi.fn<typeof fetch>(async (url, init) => {
      expect(String(url)).toBe("https://api.openai.com/v1/chat/completions");
      const headers = init?.headers as Record<string, string>;
      expect(headers.Authorization).toBe("Bearer sk-test-key");

      return new Response(
        JSON.stringify({
          choices: [
            {
              message: {
                content: "```text\n你好，你好嗎？\n```",
              },
            },
          ],
        }),
        { status: 200, headers: { "Content-Type": "application/json" } }
      );
    });

    const provider = new OpenAICompatibleProvider({
      apiKey: "sk-test-key",
      model: "gpt-4o-mini",
      baseUrl: "https://api.openai.com/v1",
      fetchImpl: mockFetch,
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

    expect(result).toBe("你好，你好嗎？");
  });

  it("maps upstream 429 and 500 errors to typed AppErrors", async () => {
    const provider429 = new OpenAICompatibleProvider({
      apiKey: "sk-test",
      model: "gpt-4o-mini",
      baseUrl: "https://api.openai.com/v1",
      fetchImpl: async () => new Response("rate limited", { status: 429 }),
    });

    await expect(
      provider429.translate(
        { text: "Xin chào", sourceLanguage: "vi", targetLanguage: "zh-CN", tone: "natural" },
        new AbortController().signal
      )
    ).rejects.toMatchObject({ statusCode: 429, code: "UPSTREAM_RATE_LIMITED" });

    const provider500 = new GeminiProvider({
      apiKey: "gm-test",
      model: "gemini-2.5-flash",
      baseUrl: "https://generativelanguage.googleapis.com/v1beta",
      fetchImpl: async () => new Response("internal error", { status: 500 }),
    });

    await expect(
      provider500.translate(
        { text: "Xin chào", sourceLanguage: "vi", targetLanguage: "zh-CN", tone: "natural" },
        new AbortController().signal
      )
    ).rejects.toBeInstanceOf(AppError);
  });

  it("requires API keys in environment config when selecting gemini or openai", () => {
    expect(() =>
      loadConfig({ TRANSLATION_PROVIDER: "gemini", GEMINI_API_KEY: "" })
    ).toThrow(/GEMINI_API_KEY/);

    expect(() =>
      loadConfig({ TRANSLATION_PROVIDER: "openai", OPENAI_API_KEY: "" })
    ).toThrow(/OPENAI_API_KEY/);
  });
});
