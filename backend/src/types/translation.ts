import { z } from "zod";

export const SourceLanguageSchema = z.literal("vi");
export const TargetLanguageSchema = z.enum(["zh-CN", "zh-TW"]);
export const TranslationToneSchema = z.enum(["natural", "casual", "polite", "gaming"]);

export type SourceLanguage = z.infer<typeof SourceLanguageSchema>;
export type TargetLanguage = z.infer<typeof TargetLanguageSchema>;
export type TranslationTone = z.infer<typeof TranslationToneSchema>;

export function createTranslateRequestSchema(maxTextLength: number) {
  return z
    .object({
      text: z
        .string({
          error: (issue) =>
            issue.input === undefined ? "text is required" : "text must be a string",
        })
        .transform((value) => value.trim())
        .refine((value) => value.length > 0, {
          message: "text must not be empty",
        })
        .refine((value) => value.length <= maxTextLength, {
          message: `text must not exceed ${maxTextLength} characters`,
        }),
      source_language: SourceLanguageSchema.default("vi"),
      target_language: TargetLanguageSchema.default("zh-CN"),
      tone: TranslationToneSchema.default("natural"),
    })
    .strict();
}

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
}

export interface ApiErrorResponse {
  success: false;
  error: {
    code: string;
    message: string;
  };
}

export class AppError extends Error {
  public readonly statusCode: number;
  public readonly code: string;
  public readonly retryAfterSeconds?: number;

  constructor(statusCode: number, code: string, message: string, retryAfterSeconds?: number) {
    super(message);
    this.name = "AppError";
    this.statusCode = statusCode;
    this.code = code;
    this.retryAfterSeconds = retryAfterSeconds;
  }
}
