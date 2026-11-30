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

export interface OllamaProviderOptions {
  baseUrl: string;
  model: string;
  apiKey?: string;
  maxOutputTokens: number;
  numCtx?: number;
  keepAlive?: string;
  retryPolicy: RetryPolicyOptions;
  fetchFn?: FetchLike;
}

interface OllamaChatResponse {
  message?: {
    role?: unknown;
    content?: unknown;
    thinking?: unknown;
  };
  prompt_eval_count?: unknown;
  eval_count?: unknown;
}

/**
 * Official Ollama REST API (`/api/chat`) translation adapter.
 * Works with local Ollama (`http://127.0.0.1:11434`, no API key required) or
 * authenticated remote/proxied Ollama instances via optional Bearer header.
 */
export class OllamaTranslationProvider implements TranslationProvider {
  public readonly name = "ollama";
  public readonly isMock = false;
  public readonly isAvailable = true;

  private readonly baseUrl: string;
  private readonly model: string;
  private readonly apiKey: string;
  private readonly maxOutputTokens: number;
  private readonly numCtx: number;
  private readonly keepAlive: string;
  private readonly retryPolicy: RetryPolicyOptions;
  private readonly fetchFn: FetchLike;

  constructor(options: OllamaProviderOptions) {
    if (!options.baseUrl.trim()) {
      throw new Error("OllamaTranslationProvider requires a non-empty baseUrl.");
    }
    if (!options.model.trim()) {
      throw new Error("OllamaTranslationProvider requires a non-empty model.");
    }
    this.baseUrl = options.baseUrl.replace(/\/+$/, "");
    this.model = options.model.trim();
    this.apiKey = (options.apiKey ?? "").trim();
    this.maxOutputTokens = options.maxOutputTokens;
    this.numCtx = options.numCtx ?? 2048;
    this.keepAlive = (options.keepAlive ?? "").trim();
    this.retryPolicy = options.retryPolicy;
    this.fetchFn = options.fetchFn ?? fetch;
  }

  public async translate(
    input: ProviderTranslateInput,
    signal: AbortSignal
  ): Promise<ProviderTranslateOutput> {
    const prompt = buildTranslationPrompt(input);
    const endpoint = `${this.baseUrl}/api/chat`;

    const requestBody: Record<string, unknown> = {
      model: this.model,
      stream: false,
      think: false,
      messages: [
        { role: "system", content: prompt.systemInstruction },
        { role: "user", content: prompt.userMessage },
      ],
      options: {
        temperature: 0.2,
        num_predict: this.maxOutputTokens,
        num_ctx: this.numCtx,
      },
    };
    if (this.keepAlive) {
      requestBody.keep_alive = this.keepAlive;
    }

    const headers: Record<string, string> = {
      "Content-Type": "application/json",
      Accept: "application/json",
    };
    if (this.apiKey) {
      headers.Authorization = `Bearer ${this.apiKey}`;
    }

    return executeWithBoundedRetry(
      async () => {
        const response = await this.fetchFn(endpoint, {
          method: "POST",
          headers,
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

        const parsed = await parseJsonSafely<OllamaChatResponse>(response);
        const rawText = extractOllamaText(parsed);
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

        const usage = extractOllamaUsage(parsed);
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

function extractOllamaText(data: OllamaChatResponse): string {
  if (!data.message || typeof data.message !== "object") {
    throw new ProviderAttemptError(
      new AppError(
        502,
        "INVALID_PROVIDER_RESPONSE",
        "Translation provider returned an unexpected response format."
      ),
      false
    );
  }
  if (typeof data.message.content !== "string") {
    return "";
  }
  return data.message.content;
}

function extractOllamaUsage(data: OllamaChatResponse): ProviderTokenUsage | undefined {
  const usage: ProviderTokenUsage = {};
  if (typeof data.prompt_eval_count === "number") {
    usage.promptTokens = data.prompt_eval_count;
  }
  if (typeof data.eval_count === "number") {
    usage.completionTokens = data.eval_count;
  }
  if (usage.promptTokens !== undefined && usage.completionTokens !== undefined) {
    usage.totalTokens = usage.promptTokens + usage.completionTokens;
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
