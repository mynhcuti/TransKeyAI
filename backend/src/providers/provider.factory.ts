import type { AppConfig } from "../config/env.js";
import { GeminiTranslationProvider, type FetchLike } from "./gemini-translation.provider.js";
import { LibreTranslateProvider } from "./libretranslate.provider.js";
import { MockTranslationProvider } from "./mock-translation.provider.js";
import { OllamaTranslationProvider } from "./ollama-translation.provider.js";
import { OpenAICompatibleTranslationProvider } from "./openai-compatible-translation.provider.js";
import type { TranslationProvider } from "./translation-provider.interface.js";
import { UnavailableTranslationProvider } from "./unavailable-translation.provider.js";

export interface ProviderFactoryDependencies {
  fetchFn?: FetchLike;
}

/**
 * Instantiates ONLY the explicitly configured translation provider.
 * Never silently falls back to MockTranslationProvider when a real provider fails or is misconfigured.
 */
export function createTranslationProvider(
  config: AppConfig,
  deps: ProviderFactoryDependencies = {}
): TranslationProvider {
  const retryPolicy = {
    maxRetries: config.PROVIDER_MAX_RETRIES,
    baseDelayMs: config.PROVIDER_RETRY_BASE_DELAY_MS,
  };

  switch (config.TRANSLATION_PROVIDER) {
    case "gemini":
      return new GeminiTranslationProvider({
        apiKey: config.GEMINI_API_KEY,
        model: config.GEMINI_MODEL,
        baseUrl: config.GEMINI_BASE_URL,
        maxOutputTokens: config.GEMINI_MAX_OUTPUT_TOKENS,
        retryPolicy,
        fetchFn: deps.fetchFn,
      });

    case "openai-compatible":
      return new OpenAICompatibleTranslationProvider({
        apiKey: config.OPENAI_COMPATIBLE_API_KEY,
        baseUrl: config.OPENAI_COMPATIBLE_BASE_URL,
        model: config.OPENAI_COMPATIBLE_MODEL,
        maxOutputTokens: config.OPENAI_COMPATIBLE_MAX_OUTPUT_TOKENS,
        retryPolicy,
        fetchFn: deps.fetchFn,
      });

    case "ollama":
      return new OllamaTranslationProvider({
        baseUrl: config.OLLAMA_BASE_URL,
        model: config.OLLAMA_MODEL,
        apiKey: config.OLLAMA_API_KEY,
        maxOutputTokens: config.OLLAMA_MAX_OUTPUT_TOKENS,
        numCtx: config.OLLAMA_NUM_CTX,
        keepAlive: config.OLLAMA_KEEP_ALIVE,
        retryPolicy,
        fetchFn: deps.fetchFn,
      });

    case "libretranslate":
      return new LibreTranslateProvider(
        config.LIBRETRANSLATE_BASE_URL,
        config.LIBRETRANSLATE_API_KEY,
        retryPolicy,
        deps.fetchFn
      );

    case "mock":
      return new MockTranslationProvider();

    case "none":
      return new UnavailableTranslationProvider();
  }
}
