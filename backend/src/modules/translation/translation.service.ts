import type {
  ProviderTokenUsage,
  TranslationProvider,
} from "../../providers/translation-provider.interface.js";
import { AppError } from "../../utils/errors.js";
import type {
  TranslateRequestPayload,
  TranslateSuccessResponse,
} from "./translation.types.js";

export interface TranslationServiceOptions {
  provider: TranslationProvider;
  timeoutMs: number;
}

export interface TranslationExecutionResult {
  response: TranslateSuccessResponse;
  usage?: ProviderTokenUsage;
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

  public get isAvailable(): boolean {
    return this.provider.isAvailable;
  }

  public get isMock(): boolean {
    return this.provider.isMock;
  }

  public async translate(
    payload: TranslateRequestPayload,
    requestId: string
  ): Promise<TranslateSuccessResponse> {
    const execution = await this.translateWithMetadata(payload, requestId);
    return execution.response;
  }

  public async translateWithMetadata(
    payload: TranslateRequestPayload,
    requestId: string
  ): Promise<TranslationExecutionResult> {
    if (!this.provider.isAvailable) {
      throw new AppError(
        503,
        "TRANSLATION_SERVICE_UNAVAILABLE",
        "Translation service is currently unavailable."
      );
    }

    const controller = new AbortController();
    const timeoutHandle = setTimeout(() => {
      controller.abort();
    }, this.timeoutMs);

    try {
      const result = await this.provider.translate(
        {
          text: payload.text,
          sourceLanguage: payload.source_language,
          targetLanguage: payload.target_language,
          tone: payload.tone,
        },
        controller.signal
      );

      const cleaned = result.translatedText.trim();
      if (!cleaned) {
        throw new AppError(
          502,
          "EMPTY_PROVIDER_RESPONSE",
          "Translation provider returned an empty response."
        );
      }

      return {
        response: {
          success: true,
          translated_text: cleaned,
          source_language: payload.source_language,
          target_language: payload.target_language,
          request_id: requestId,
          provider: result.provider,
          is_mock: result.isMock,
        },
        usage: result.usage,
      };
    } catch (error: unknown) {
      if (error instanceof AppError) {
        throw error;
      }
      if (isAbortError(error) || controller.signal.aborted) {
        throw new AppError(
          504,
          "PROVIDER_TIMEOUT",
          "Translation request timed out. Please retry."
        );
      }
      throw new AppError(
        502,
        "PROVIDER_ERROR",
        "Translation provider could not process the request."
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
