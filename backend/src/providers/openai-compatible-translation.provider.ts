import { AppError } from "../utils/errors.js";
import type { FetchLike } from "./gemini-translation.provider.js";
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

export interface OpenAICompatibleProviderOptions {
  apiKey: string;
  baseUrl: string;
  model: string;
  maxOutputTokens: number;
  retryPolicy: RetryPolicyOptions;
  fetchFn?: FetchLike;
}

interface OpenAICompatibleContentPart {
  type?: unknown;
  text?: unknown;
}

interface OpenAICompatibleChatResponse {
  choices?: Array<{
    message?: {
      content?: unknown;
    };
  }>;
  usage?: {
    prompt_tokens?: unknown;
    completion_tokens?: unknown;
    total_tokens?: unknown;
  };
}

/**
 * Provider-agnostic OpenAI-compatible Chat Completions translation adapter.
 * Works with OpenAI, OpenRouter, DeepSeek, Groq, Together, Fireworks, or self-hosted gateways
 * using only the common `/chat/completions` contract.
 */
export class OpenAICompatibleTranslationProvider implements TranslationProvider {
  public readonly name = "openai-compatible";
  public readonly isMock = false;
  public readonly isAvailable = true;

  private readonly apiKey: string;
  private readonly baseUrl: string;
  private readonly model: string;
  private readonly maxOutputTokens: number;
  private readonly retryPolicy: RetryPolicyOptions;
  private readonly fetchFn: FetchLike;

  constructor(options: OpenAICompatibleProviderOptions) {
    if (!options.apiKey.trim()) {
      throw new Error("OpenAICompatibleTranslationProvider requires a non-empty apiKey.");
    }
    if (!options.baseUrl.trim()) {
      throw new Error("OpenAICompatibleTranslationProvider requires a non-empty baseUrl.");
    }
    if (!options.model.trim()) {
      throw new Error("OpenAICompatibleTranslationProvider requires a non-empty model.");
    }
    this.apiKey = options.apiKey.trim();
    this.baseUrl = options.baseUrl.replace(/\/+$/, "");
    this.model = options.model.trim();
    this.maxOutputTokens = options.maxOutputTokens;
    this.retryPolicy = options.retryPolicy;
    this.fetchFn = options.fetchFn ?? fetch;
  }

  public async translate(
    input: ProviderTranslateInput,
    signal: AbortSignal
  ): Promise<ProviderTranslateOutput> {
    const prompt = buildTranslationPrompt(input);
    const endpoint = `${this.baseUrl}/chat/completions`;

    const requestBody = {
      model: this.model,
      messages: [
        { role: "system", content: prompt.systemInstruction },
        { role: "user", content: prompt.userMessage },
      ],
      temperature: 0.2,
      max_tokens: this.maxOutputTokens,
    };

    return executeWithBoundedRetry(
      async () => {
        const response = await this.fetchFn(endpoint, {
          method: "POST",
          headers: {
            "Content-Type": "application/json",
            Accept: "application/json",
            Authorization: `Bearer ${this.apiKey}`,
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

        const parsed = await parseJsonSafely<OpenAICompatibleChatResponse>(response);
        const rawText = extractOpenAICompatibleText(parsed);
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

        const usage = extractOpenAIUsage(parsed);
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

function extractOpenAICompatibleText(data: OpenAICompatibleChatResponse): string {
  if (!Array.isArray(data.choices)) {
    throw new ProviderAttemptError(
      new AppError(
        502,
        "INVALID_PROVIDER_RESPONSE",
        "Translation provider returned an unexpected response format."
      ),
      false
    );
  }

  const content = data.choices[0]?.message?.content;
  if (typeof content === "string") {
    return content;
  }

  if (Array.isArray(content)) {
    return (content as OpenAICompatibleContentPart[])
      .filter((part) => part && typeof part === "object" && typeof part.text === "string")
      .map((part) => part.text as string)
      .join("");
  }

  return "";
}

function extractOpenAIUsage(data: OpenAICompatibleChatResponse): ProviderTokenUsage | undefined {
  const usageData = data.usage;
  if (!usageData || typeof usageData !== "object") {
    return undefined;
  }
  const usage: ProviderTokenUsage = {};
  if (typeof usageData.prompt_tokens === "number") {
    usage.promptTokens = usageData.prompt_tokens;
  }
  if (typeof usageData.completion_tokens === "number") {
    usage.completionTokens = usageData.completion_tokens;
  }
  if (typeof usageData.total_tokens === "number") {
    usage.totalTokens = usageData.total_tokens;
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
