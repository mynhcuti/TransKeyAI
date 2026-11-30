import type { AppConfig } from "../config/env.js";
import { MockTranslationProvider } from "./mock-translation.provider.js";
import type { TranslationProvider } from "./translation-provider.interface.js";
import { UnavailableTranslationProvider } from "./unavailable-translation.provider.js";

export function createTranslationProvider(config: AppConfig): TranslationProvider {
  switch (config.TRANSLATION_PROVIDER) {
    case "mock":
      return new MockTranslationProvider();
    case "none":
      return new UnavailableTranslationProvider();
  }
}
