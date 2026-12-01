import type {
  ProviderTranslateInput,
  ProviderTranslateOutput,
  TranslationProvider,
} from "./translation-provider.interface.js";

const SIMPLIFIED_PHRASES: Record<string, string> = {
  "xin chào, bạn có muốn lập đội cùng tôi không?": "你好，你想和我组队吗？",
  "xin chào, bạn khỏe không?": "你好，你好吗？",
  "xin chào": "你好",
  "cảm ơn bạn": "谢谢你",
  "cảm ơn": "谢谢",
  "đi mid đi": "去中路吧",
  "đi mid đi, tôi hỗ trợ": "去中路吧，我来支援",
  "tập trung đánh boss": "集中打Boss",
  "đừng vào vội, chờ team": "别急着上，等队友",
  "đợi tôi một chút": "等我一下",
  "đợi tôi 5 phút nhé": "等我5分钟吧",
  "chơi hay lắm": "打得真好",
  "nam ơi, ra gank đường top giúp mình với!": "Nam，来上路帮我gank一下！",
};

const TRADITIONAL_PHRASES: Record<string, string> = {
  "xin chào, bạn có muốn lập đội cùng tôi không?": "你好，你想和我組隊嗎？",
  "xin chào, bạn khỏe không?": "你好，你好嗎？",
  "xin chào": "你好",
  "cảm ơn bạn": "謝謝你",
  "cảm ơn": "謝謝",
  "đi mid đi": "去中路吧",
  "đi mid đi, tôi hỗ trợ": "去中路吧，我來支援",
  "tập trung đánh boss": "集中打Boss",
  "đừng vào vội, chờ team": "別急著上，等隊友",
  "đợi tôi một chút": "等我一下",
  "đợi tôi 5 phút nhé": "等我5分鐘吧",
  "chơi hay lắm": "打得真好",
  "nam ơi, ra gank đường top giúp mình với!": "Nam，來上路幫我gank一下！",
};

const ENGLISH_PHRASES: Record<string, string> = {
  "xin chào": "Hello",
  "cảm ơn": "Thank you",
  "cảm ơn bạn": "Thank you",
  "tập trung đánh boss": "Focus on the boss",
  "đi mid đi": "Go mid",
  "đợi tôi một chút": "Wait a moment",
  "chơi hay lắm": "Well played!",
};

const JAPANESE_PHRASES: Record<string, string> = {
  "xin chào": "こんにちは",
  "cảm ơn": "ありがとう",
  "tập trung đánh boss": "ボスに集中して",
  "đợi tôi một chút": "ちょっと待って",
};

const KOREAN_PHRASES: Record<string, string> = {
  "xin chào": "안녕하세요",
  "cảm ơn": "감사합니다",
  "tập trung đánh boss": "보스에 집중해",
  "đợi tôi một chút": "잠깐만 기다려줘",
};

const PHRASE_MAPS: Partial<Record<ProviderTranslateInput["targetLanguage"], Record<string, string>>> = {
  "zh-CN": SIMPLIFIED_PHRASES,
  "zh-TW": TRADITIONAL_PHRASES,
  en: ENGLISH_PHRASES,
  ja: JAPANESE_PHRASES,
  ko: KOREAN_PHRASES,
};

/**
 * Deterministic development/test translation provider for Milestone 4.
 * Explicitly identifies itself via `name = "mock"` and `isMock = true`.
 * Never impersonates a live AI translation provider.
 */
export class MockTranslationProvider implements TranslationProvider {
  public readonly name = "mock";
  public readonly isMock = true;
  public readonly isAvailable = true;

  public async translate(
    input: ProviderTranslateInput,
    signal: AbortSignal
  ): Promise<ProviderTranslateOutput> {
    if (signal.aborted) {
      throw new DOMException("Aborted", "AbortError");
    }

    const map = PHRASE_MAPS[input.targetLanguage] ?? {};
    const tag = `[MOCK ${input.targetLanguage}]`;

    const lines = input.text.split(/\r?\n/);
    const translatedLines = lines.map((rawLine) => {
      const trimmed = rawLine.trim();
      if (!trimmed) {
        return "";
      }
      const matched = map[trimmed.toLowerCase()];
      if (matched) {
        return matched;
      }
      return `${tag} ${trimmed}`;
    });

    return {
      translatedText: translatedLines.join("\n"),
      provider: this.name,
      isMock: true,
    };
  }
}
