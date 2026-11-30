import { AppError } from "../utils/errors.js";
import type {
  ProviderTranslateInput,
  ProviderTranslateOutput,
  TranslationProvider,
} from "./translation-provider.interface.js";

/**
 * Explicit fail-closed provider used when no live AI translation provider is configured.
 * Guarantees the backend returns HTTP 503 instead of silently serving fake mock translations.
 */
export class UnavailableTranslationProvider implements TranslationProvider {
  public readonly name = "unconfigured";
  public readonly isMock = false;
  public readonly isAvailable = false;

  public async translate(
    _input: ProviderTranslateInput,
    _signal: AbortSignal
  ): Promise<ProviderTranslateOutput> {
    throw new AppError(
      503,
      "TRANSLATION_SERVICE_UNAVAILABLE",
      "Translation service is not configured. Configure a production provider or enable mock mode in development."
    );
  }
}
