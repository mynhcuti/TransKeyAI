import { describe, expect, it } from "vitest";
import { MockTranslationProvider } from "../../src/providers/mock-translation.provider.js";

describe("MockTranslationProvider", () => {
  const provider = new MockTranslationProvider();

  it("explicitly identifies itself as a mock implementation", () => {
    expect(provider.name).toBe("mock");
    expect(provider.isMock).toBe(true);
    expect(provider.isAvailable).toBe(true);
  });

  it("returns deterministic translations for known Vietnamese chat/gaming phrases", async () => {
    const controller = new AbortController();
    const zhCN = await provider.translate(
      {
        text: "Xin chào, bạn có muốn lập đội cùng tôi không?",
        sourceLanguage: "vi",
        targetLanguage: "zh-CN",
        tone: "natural",
      },
      controller.signal
    );
    expect(zhCN.translatedText).toBe("你好，你想和我组队吗？");
    expect(zhCN.isMock).toBe(true);

    const zhTW = await provider.translate(
      {
        text: "Tập trung đánh boss",
        sourceLanguage: "vi",
        targetLanguage: "zh-TW",
        tone: "gaming",
      },
      controller.signal
    );
    expect(zhTW.translatedText).toBe("集中打Boss");
    expect(zhTW.isMock).toBe(true);
  });

  it("prefixes unknown phrases clearly as mock output and handles multiline input", async () => {
    const controller = new AbortController();
    const result = await provider.translate(
      {
        text: "Xin chào\nCâu kiểm thử không có trong từ điển",
        sourceLanguage: "vi",
        targetLanguage: "zh-CN",
        tone: "natural",
      },
      controller.signal
    );
    expect(result.translatedText).toBe("你好\n[MOCK zh-CN] Câu kiểm thử không có trong từ điển");
  });

  it("respects an already-aborted AbortSignal", async () => {
    const controller = new AbortController();
    controller.abort();
    await expect(
      provider.translate(
        {
          text: "Xin chào",
          sourceLanguage: "vi",
          targetLanguage: "zh-CN",
          tone: "natural",
        },
        controller.signal
      )
    ).rejects.toThrow();
  });
});
