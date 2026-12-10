import { z } from "zod";
import { AppError } from "../utils/errors.js";
import type { FetchLike } from "./gemini-translation.provider.js";
import { executeWithBoundedRetry, mapUpstreamHttpError, type RetryPolicyOptions } from "./http-retry.js";
import type { ProviderTranslateInput, ProviderTranslateOutput, TranslationProvider } from "./translation-provider.interface.js";

const translationSchema = z.object({ translatedText: z.string() });
const chineseCodes: Partial<Record<ProviderTranslateInput["targetLanguage"], string>> = {
  "zh-CN": "zh-Hans",
  "zh-TW": "zh-Hant",
};

export class LibreTranslateProvider implements TranslationProvider {
  public readonly name = "libretranslate";
  public readonly isMock = false;
  public readonly isAvailable = true;

  constructor(
    private readonly baseUrl: string,
    private readonly apiKey: string,
    private readonly retryPolicy: RetryPolicyOptions,
    private readonly fetchFn: FetchLike = fetch
  ) {}

  public async translate(
    input: ProviderTranslateInput,
    signal: AbortSignal
  ): Promise<ProviderTranslateOutput> {
    const body = JSON.stringify({
      q: input.text,
      source: input.sourceLanguage,
      target: chineseCodes[input.targetLanguage] ?? input.targetLanguage,
      format: "text",
      ...(this.apiKey ? { api_key: this.apiKey } : {}),
    });

    return executeWithBoundedRetry(async () => {
      const response = await this.fetchFn(`${this.baseUrl}/translate`, {
        method: "POST",
        headers: { "Content-Type": "application/json", Accept: "application/json" },
        body,
        redirect: "error",
        signal,
      });
      if (!response.ok) {
        throw mapUpstreamHttpError(response.status, response.headers.get("retry-after"), "");
      }

      let payload: unknown;
      try {
        payload = await response.json();
      } catch (error) {
        if (signal.aborted) throw error;
      }
      const data = translationSchema.safeParse(payload);
      if (!data.success) {
        throw new AppError(502, "INVALID_PROVIDER_RESPONSE", "Translation provider returned an unexpected response format.");
      }
      const translatedText = data.data.translatedText.trim();
      if (!translatedText) {
        throw new AppError(502, "EMPTY_PROVIDER_RESPONSE", "Translation provider returned an empty response.");
      }
      return { translatedText, provider: this.name, isMock: this.isMock };
    }, signal, this.retryPolicy);
  }
}
