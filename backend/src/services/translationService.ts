import type { TranslationProvider } from "../providers/TranslationProvider.js";
import {
  AppError,
  type TranslateRequestPayload,
  type TranslateSuccessResponse,
} from "../types/translation.js";

export interface TranslationServiceOptions {
  provider: TranslationProvider;
  timeoutMs: number;
}

export class TranslationService {
  private readonly provider: TranslationProvider;
  private readonly timeoutMs: number;

  constructor(options: TranslationServiceOptions) {
    this.provider = options.provider;
    this.timeoutMs = options.timeoutMs;
  }

  public get providerName(): string {
    return this.provider.name;
  }

  public async translate(payload: TranslateRequestPayload): Promise<TranslateSuccessResponse> {
    const controller = new AbortController();
    const timeoutHandle = setTimeout(() => {
      controller.abort();
    }, this.timeoutMs);

    try {
      const translatedText = await this.provider.translate(
        {
          text: payload.text,
          sourceLanguage: payload.source_language,
          targetLanguage: payload.target_language,
          tone: payload.tone,
        },
        controller.signal
      );

      const trimmed = translatedText.trim();
      if (!trimmed) {
        throw new AppError(502, "EMPTY_PROVIDER_RESPONSE", "Translation returned empty text.");
      }

      return {
        success: true,
        translated_text: trimmed,
        source_language: payload.source_language,
        target_language: payload.target_language,
      };
    } catch (error: unknown) {
      if (error instanceof AppError) {
        throw error;
      }
      if (isAbortError(error) || controller.signal.aborted) {
        throw new AppError(
          504,
          "PROVIDER_TIMEOUT",
          "Translation provider timed out. Please retry."
        );
      }
      throw new AppError(
        502,
        "PROVIDER_UNAVAILABLE",
        "Translation provider failed to process the request."
      );
    } finally {
      clearTimeout(timeoutHandle);
    }
  }
}

function isAbortError(error: unknown): boolean {
  return (
    typeof error === "object" &&
    error !== null &&
    "name" in error &&
    (error as { name?: unknown }).name === "AbortError"
  );
}
