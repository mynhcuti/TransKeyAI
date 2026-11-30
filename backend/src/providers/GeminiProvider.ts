import { AppError } from "../types/translation.js";
import { buildSystemPrompt, buildUserPrompt, sanitizeModelOutput } from "./promptBuilder.js";
import type { ProviderTranslateInput, TranslationProvider } from "./TranslationProvider.js";

export interface GeminiProviderOptions {
  apiKey: string;
  model: string;
  baseUrl: string;
  fetchImpl?: typeof fetch;
}

interface GeminiResponsePayload {
  candidates?: Array<{
    content?: {
      parts?: Array<{
        text?: string;
      }>;
    };
  }>;
  error?: {
    message?: string;
  };
}

export class GeminiProvider implements TranslationProvider {
  public readonly name = "gemini";
  private readonly apiKey: string;
  private readonly model: string;
  private readonly baseUrl: string;
  private readonly fetchImpl: typeof fetch;

  constructor(options: GeminiProviderOptions) {
    this.apiKey = options.apiKey;
    this.model = options.model;
    this.baseUrl = options.baseUrl.replace(/\/+$/, "");
    this.fetchImpl = options.fetchImpl ?? fetch;
  }

  public async translate(input: ProviderTranslateInput, signal: AbortSignal): Promise<string> {
    const endpoint = `${this.baseUrl}/models/${encodeURIComponent(this.model)}:generateContent`;

    const body = {
      systemInstruction: {
        parts: [{ text: buildSystemPrompt(input.targetLanguage, input.tone) }],
      },
      contents: [
        {
          role: "user",
          parts: [{ text: buildUserPrompt(input.text) }],
        },
      ],
      generationConfig: {
        temperature: 0.2,
        maxOutputTokens: 1024,
      },
    };

    const response = await this.fetchImpl(endpoint, {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        "x-goog-api-key": this.apiKey,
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

    const payload = (await response.json()) as GeminiResponsePayload;
    const rawText = payload.candidates?.[0]?.content?.parts
      ?.map((part) => part.text ?? "")
      .join("") ?? "";

    const cleaned = sanitizeModelOutput(rawText);
    if (!cleaned) {
      throw new AppError(502, "EMPTY_PROVIDER_RESPONSE", "Translation provider returned empty output.");
    }

    return cleaned;
  }
}
