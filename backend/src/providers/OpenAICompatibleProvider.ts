import { AppError } from "../types/translation.js";
import { buildSystemPrompt, buildUserPrompt, sanitizeModelOutput } from "./promptBuilder.js";
import type { ProviderTranslateInput, TranslationProvider } from "./TranslationProvider.js";

export interface OpenAIProviderOptions {
  apiKey: string;
  model: string;
  baseUrl: string;
  fetchImpl?: typeof fetch;
}

interface OpenAIChatCompletionResponse {
  choices?: Array<{
    message?: {
      content?: string | null;
    };
  }>;
}

export class OpenAICompatibleProvider implements TranslationProvider {
  public readonly name = "openai";
  private readonly apiKey: string;
  private readonly model: string;
  private readonly baseUrl: string;
  private readonly fetchImpl: typeof fetch;

  constructor(options: OpenAIProviderOptions) {
    this.apiKey = options.apiKey;
    this.model = options.model;
    this.baseUrl = options.baseUrl.replace(/\/+$/, "");
    this.fetchImpl = options.fetchImpl ?? fetch;
  }

  public async translate(input: ProviderTranslateInput, signal: AbortSignal): Promise<string> {
    const endpoint = `${this.baseUrl}/chat/completions`;

    const body = {
      model: this.model,
      temperature: 0.2,
      messages: [
        { role: "system", content: buildSystemPrompt(input.targetLanguage, input.tone) },
        { role: "user", content: buildUserPrompt(input.text) },
      ],
    };

    const response = await this.fetchImpl(endpoint, {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        Authorization: `Bearer ${this.apiKey}`,
      },
      body: JSON.stringify(body),
      signal,
    });

    if (!response.ok) {
      if (response.status === 429) {
        throw new AppError(429, "UPSTREAM_RATE_LIMITED", "Translation provider rate limit reached.");
      }
      throw new AppError(
        502,
        "PROVIDER_ERROR",
        `Translation provider returned HTTP ${response.status}.`
      );
    }

    const payload = (await response.json()) as OpenAIChatCompletionResponse;
    const rawText = payload.choices?.[0]?.message?.content ?? "";
    const cleaned = sanitizeModelOutput(rawText);

    if (!cleaned) {
      throw new AppError(502, "EMPTY_PROVIDER_RESPONSE", "Translation provider returned empty output.");
    }

    return cleaned;
  }
}
