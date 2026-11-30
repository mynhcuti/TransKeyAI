import type { AppConfig } from "../config/env.js";
import { GeminiProvider } from "./GeminiProvider.js";
import { MockTranslationProvider } from "./MockTranslationProvider.js";
import { OpenAICompatibleProvider } from "./OpenAICompatibleProvider.js";
import type { TranslationProvider } from "./TranslationProvider.js";

export function createTranslationProvider(config: AppConfig): TranslationProvider {
  switch (config.TRANSLATION_PROVIDER) {
    case "gemini":
      return new GeminiProvider({
        apiKey: config.GEMINI_API_KEY,
        model: config.GEMINI_MODEL,
        baseUrl: config.GEMINI_BASE_URL,
      });
    case "openai":
      return new OpenAICompatibleProvider({
        apiKey: config.OPENAI_API_KEY,
        model: config.OPENAI_MODEL,
        baseUrl: config.OPENAI_BASE_URL,
      });
    case "mock":
      return new MockTranslationProvider();
  }
}
