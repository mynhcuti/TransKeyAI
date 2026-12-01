export type SourceLanguage = "vi";
export type TargetLanguage =
  | "zh-CN"
  | "zh-TW"
  | "en"
  | "ja"
  | "ko"
  | "th"
  | "id"
  | "fr"
  | "de"
  | "es"
  | "pt"
  | "ru";
export type TranslationTone = "natural" | "casual" | "polite" | "gaming";

export interface TranslateRequestPayload {
  text: string;
  source_language: SourceLanguage;
  target_language: TargetLanguage;
  tone: TranslationTone;
}

export interface TranslateSuccessResponse {
  success: true;
  translated_text: string;
  source_language: SourceLanguage;
  target_language: TargetLanguage;
  request_id: string;
  provider: string;
  is_mock: boolean;
}
