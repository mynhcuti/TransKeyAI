import { AppError } from "../utils/errors.js";
import {
  executeWithBoundedRetry,
  mapUpstreamHttpError,
  ProviderAttemptError,
  type RetryPolicyOptions,
} from "./http-retry.js";
import { buildTranslationPrompt, normalizeTranslationOutput } from "./prompt-builder.js";
import type {
  ProviderTokenUsage,
  ProviderTranslateInput,
  ProviderTranslateOutput,
  TranslationProvider,
} from "./translation-provider.interface.js";

export type FetchLike = (
  input: string | URL,
  init?: RequestInit
) => Promise<Response>;

export interface GeminiProviderOptions {
  apiKey: string;
  model: string;
  baseUrl: string;
  maxOutputTokens: number;
  retryPolicy: RetryPolicyOptions;
  fetchFn?: FetchLike;
}

interface GeminiResponsePart {
  text?: unknown;
  thought?: unknown;
}

interface GeminiGenerateContentResponse {
  candidates?: Array<{
    content?: {
      parts?: GeminiResponsePart[];
    };
  }>;
  usageMetadata?: {
    promptTokenCount?: unknown;
    candidatesTokenCount?: unknown;
    totalTokenCount?: unknown;
  };
}

/**
 * Official Google Gemini REST API (`generateContent`) translation adapter.
 * Passes API credentials exclusively via the `x-goog-api-key` HTTP header (never in URLs).
 */
export class GeminiTranslationProvider implements TranslationProvider {
  public readonly name = "gemini";
  public readonly isMock = false;
  public readonly isAvailable = true;

  private readonly apiKey: string;
  private readonly model: string;
  private readonly baseUrl: string;
  private readonly maxOutputTokens: number;
  private readonly retryPolicy: RetryPolicyOptions;
  private readonly fetchFn: FetchLike;

  constructor(options: GeminiProviderOptions) {
    if (!options.apiKey.trim()) {
      throw new Error("GeminiTranslationProvider requires a non-empty apiKey.");
    }
    if (!options.model.trim()) {
      throw new Error("GeminiTranslationProvider requires a non-empty model.");
    }
    this.apiKey = options.apiKey.trim();
    this.model = options.model.trim();
    this.baseUrl = options.baseUrl.replace(/\/+$/, "");
    this.maxOutputTokens = options.maxOutputTokens;
    this.retryPolicy = options.retryPolicy;
    this.fetchFn = options.fetchFn ?? fetch;
  }

  public async translate(
    input: ProviderTranslateInput,
    signal: AbortSignal
  ): Promise<ProviderTranslateOutput> {
    const prompt = buildTranslationPrompt(input);
    const endpoint = `${this.baseUrl}/models/${encodeURIComponent(this.model)}:generateContent`;

    const requestBody = {
      systemInstruction: {
        parts: [{ text: prompt.systemInstruction }],
      },
      contents: [
        {
          role: "user",
          parts: [{ text: prompt.userMessage }],
        },
      ],
      generationConfig: {
        temperature: 0.2,
        maxOutputTokens: this.maxOutputTokens,
      },
    };

    return executeWithBoundedRetry(
      async () => {
        const response = await this.fetchFn(endpoint, {
          method: "POST",
          headers: {
            "Content-Type": "application/json",
            Accept: "application/json",
            "x-goog-api-key": this.apiKey,
          },
          body: JSON.stringify(requestBody),
          signal,
        });

        if (!response.ok) {
          const errorHint = await safeReadErrorHint(response);
          throw mapUpstreamHttpError(
            response.status,
            response.headers.get("retry-after"),
            errorHint
          );
        }

        const parsed = await parseJsonSafely<GeminiGenerateContentResponse>(response);
        const rawText = extractGeminiText(parsed);
        const normalized = normalizeTranslationOutput(rawText, input.text);

        if (!normalized) {
          throw new ProviderAttemptError(
            new AppError(
              502,
              "EMPTY_PROVIDER_RESPONSE",
              "Translation provider returned an empty response."
            ),
            false
          );
        }

        const usage = extractGeminiUsage(parsed);
        return {
          translatedText: normalized,
          provider: this.name,
          isMock: false,
          ...(usage ? { usage } : {}),
        };
      },
      signal,
      this.retryPolicy
    );
  }
}

function extractGeminiText(data: GeminiGenerateContentResponse): string {
  if (!Array.isArray(data.candidates)) {
    throw new ProviderAttemptError(
      new AppError(
        502,
        "INVALID_PROVIDER_RESPONSE",
        "Translation provider returned an unexpected response format."
      ),
      false
    );
  }

  const firstCandidate = data.candidates[0];
  const parts = firstCandidate?.content?.parts;
  if (!Array.isArray(parts)) {
    return "";
  }

  return parts
    .filter((part) => part.thought !== true && typeof part.text === "string")
    .map((part) => part.text as string)
    .join("");
}

function extractGeminiUsage(data: GeminiGenerateContentResponse): ProviderTokenUsage | undefined {
  const meta = data.usageMetadata;
  if (!meta || typeof meta !== "object") {
    return undefined;
  }
  const usage: ProviderTokenUsage = {};
  if (typeof meta.promptTokenCount === "number") {
    usage.promptTokens = meta.promptTokenCount;
  }
  if (typeof meta.candidatesTokenCount === "number") {
    usage.completionTokens = meta.candidatesTokenCount;
  }
  if (typeof meta.totalTokenCount === "number") {
    usage.totalTokens = meta.totalTokenCount;
  }
  return Object.keys(usage).length > 0 ? usage : undefined;
}

async function parseJsonSafely<T>(response: Response): Promise<T> {
  try {
    const parsed: unknown = await response.json();
    if (parsed === null || typeof parsed !== "object") {
      throw new Error("Non-object JSON payload");
    }
    return parsed as T;
  } catch {
    throw new ProviderAttemptError(
      new AppError(
        502,
        "INVALID_PROVIDER_RESPONSE",
        "Translation provider returned an invalid JSON response."
      ),
      false
    );
  }
}

async function safeReadErrorHint(response: Response): Promise<string> {
  try {
    const text = await response.text();
    return text.slice(0, 512);
  } catch {
    return "";
  }
}
