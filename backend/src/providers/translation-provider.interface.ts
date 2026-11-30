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

export interface ProviderTokenUsage {
  promptTokens?: number;
  completionTokens?: number;
  totalTokens?: number;
}

export interface ProviderTranslateOutput {
  translatedText: string;
  provider: string;
  isMock: boolean;
  usage?: ProviderTokenUsage;
}

/**
 * Provider-independent translation boundary.
 * Implemented by `MockTranslationProvider`, `UnavailableTranslationProvider`,
 * `GeminiTranslationProvider`, and `OpenAICompatibleTranslationProvider`.
 */
export interface TranslationProvider {
  readonly name: string;
  readonly isMock: boolean;
  readonly isAvailable: boolean;
  translate(input: ProviderTranslateInput, signal: AbortSignal): Promise<ProviderTranslateOutput>;
}
