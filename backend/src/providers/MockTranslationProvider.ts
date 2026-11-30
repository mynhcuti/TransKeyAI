import type { ProviderTranslateInput, TranslationProvider } from "./TranslationProvider.js";

const SIMPLIFIED_PHRASES: Record<string, string> = {
  "xin chào, bạn có muốn lập đội cùng tôi không?": "你好，你想和我组队吗？",
  "xin chào, bạn khỏe không?": "你好，你好吗？",
  "xin chào": "你好",
  "cảm ơn bạn": "谢谢你",
  "đi mid đi, tôi hỗ trợ": "去中路吧，我来支援",
  "tập trung đánh boss": "集中打Boss",
  "đừng vào vội, chờ team": "别急着上，等队友",
  "đợi tôi 5 phút nhé": "等我5分钟吧",
  "nam ơi, ra gank đường top giúp mình với!": "Nam，来上路帮我gank一下！",
};

const TRADITIONAL_PHRASES: Record<string, string> = {
  "xin chào, bạn có muốn lập đội cùng tôi không?": "你好，你想和我組隊嗎？",
  "xin chào, bạn khỏe không?": "你好，你好嗎？",
  "xin chào": "你好",
  "cảm ơn bạn": "謝謝你",
  "đi mid đi, tôi hỗ trợ": "去中路吧，我來支援",
  "tập trung đánh boss": "集中打Boss",
  "đừng vào vội, chờ team": "別急著上，等隊友",
  "đợi tôi 5 phút nhé": "等我5分鐘吧",
  "nam ơi, ra gank đường top giúp mình với!": "Nam，來上路幫我gank一下！",
};

/**
 * Deterministic local translation provider for development and automated tests.
 */
export class MockTranslationProvider implements TranslationProvider {
  public readonly name = "mock";

  public async translate(input: ProviderTranslateInput, signal: AbortSignal): Promise<string> {
    if (signal.aborted) {
      throw new DOMException("Aborted", "AbortError");
    }

    const normalized = input.text.trim().toLowerCase();
    const map = input.targetLanguage === "zh-TW" ? TRADITIONAL_PHRASES : SIMPLIFIED_PHRASES;
    const matched = map[normalized];
    if (matched) {
      return matched;
    }

    const tag = input.targetLanguage === "zh-TW" ? "[模擬繁中]" : "[模拟简中]";
    return `${tag} ${input.text.trim()}`;
  }
}
