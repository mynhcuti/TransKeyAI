import { z } from "zod";
import { AppError } from "../../utils/errors.js";
import type { TranslateRequestPayload } from "./translation.types.js";

export const SUPPORTED_SOURCE_LANGUAGES = ["vi"] as const;
export const SUPPORTED_TARGET_LANGUAGES = [
  "zh-CN",
  "zh-TW",
  "en",
  "ja",
  "ko",
  "th",
  "id",
  "fr",
  "de",
  "es",
  "pt",
  "ru",
] as const;
export const SUPPORTED_TONES = ["natural", "casual", "polite", "gaming"] as const;

export const SourceLanguageSchema = z.literal("vi");
export const TargetLanguageSchema = z.enum(SUPPORTED_TARGET_LANGUAGES);
export const TranslationToneSchema = z.enum(SUPPORTED_TONES);

/**
 * Strict schema matching the existing iOS `TranslationRequest` wire contract:
 * `{ text, source_language?, target_language?, tone? }`.
 * - Rejects unknown fields (including client-supplied provider names).
 * - Rejects null, missing, empty/whitespace-only, or oversized text without silent truncation.
 * - Rejects unsupported language pairs explicitly.
 */
const graphemeSegmenter = new Intl.Segmenter("vi", { granularity: "grapheme" });

export function createTranslateRequestSchema(maxInputLength: number) {
  return z
    .object({
      text: z
        .string({
          error: (issue) =>
            issue.input === undefined ? "text is required" : "text must be a non-null string",
        })
        .refine((value) => value.trim().length > 0, {
          message: "text must not be empty",
        })
        .refine((value) => Array.from(graphemeSegmenter.segment(value.trim())).length <= maxInputLength, {
          message: `text must not exceed ${maxInputLength} characters`,
        })
        .transform((value) => value.trim()),
      source_language: z
        .string({
          error: () => "source_language must be a string",
        })
        .default("vi"),
      target_language: z
        .string({
          error: () => "target_language must be a string",
        })
        .default("zh-CN"),
      tone: TranslationToneSchema.default("natural"),
    })
    .strict();
}

export function validateTranslateRequest(
  rawBody: unknown,
  maxInputLength: number
): TranslateRequestPayload {
  if (rawBody === null || typeof rawBody !== "object" || Array.isArray(rawBody)) {
    throw new AppError(400, "VALIDATION_ERROR", "Request body must be a JSON object.");
  }

  const schema = createTranslateRequestSchema(maxInputLength);
  const parsed = schema.safeParse(rawBody);
  if (!parsed.success) {
    const firstIssue = parsed.error.issues[0];
    const path = firstIssue?.path.join(".") || "body";
    const message = firstIssue ? `${path}: ${firstIssue.message}` : "Invalid request payload.";
    throw new AppError(400, "VALIDATION_ERROR", message);
  }

  const { text, source_language, target_language, tone } = parsed.data;

  const sourceCheck = SourceLanguageSchema.safeParse(source_language);
  const targetCheck = TargetLanguageSchema.safeParse(target_language);
  if (!sourceCheck.success || !targetCheck.success) {
    throw new AppError(
      400,
      "UNSUPPORTED_LANGUAGE_PAIR",
      "Only one-way Vietnamese (vi) to supported target languages (zh-CN, zh-TW, en, ja, ko, th, id, fr, de, es, pt, ru) is supported."
    );
  }

  return {
    text,
    source_language: sourceCheck.data,
    target_language: targetCheck.data,
    tone,
  };
}
