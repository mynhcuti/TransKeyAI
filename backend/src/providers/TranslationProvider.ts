import type { SourceLanguage, TargetLanguage, TranslationTone } from "../types/translation.js";

export interface ProviderTranslateInput {
  text: string;
  sourceLanguage: SourceLanguage;
  targetLanguage: TargetLanguage;
  tone: TranslationTone;
}

export interface TranslationProvider {
  readonly name: string;
  translate(input: ProviderTranslateInput, signal: AbortSignal): Promise<string>;
}
