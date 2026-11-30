import type {
  SourceLanguage,
  TargetLanguage,
  TranslationTone,
} from "../modules/translation/translation.types.js";

export interface ProviderTranslateInput {
  text: string;
  sourceLanguage: SourceLanguage;
  targetLanguage: TargetLanguage;
  tone: TranslationTone;
}

export interface ProviderTranslateOutput {
  translatedText: string;
  provider: string;
  isMock: boolean;
}

/**
 * Provider-independent translation boundary.
 * Milestone 4 ships with `MockTranslationProvider` (dev/test) and `UnavailableTranslationProvider`.
 * Milestone 5 will plug real AI providers (Gemini / OpenAI-compatible) behind this exact interface.
 */
export interface TranslationProvider {
  readonly name: string;
  readonly isMock: boolean;
  readonly isAvailable: boolean;
  translate(input: ProviderTranslateInput, signal: AbortSignal): Promise<ProviderTranslateOutput>;
}
