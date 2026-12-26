import { z } from "zod";

const BooleanStringSchema = z
  .enum(["true", "false"])
  .default("false")
  .transform((value) => value === "true");

const EnvSchema = z.object({
  NODE_ENV: z.enum(["development", "test", "production"]).default("development"),
  HOST: z.string().trim().min(1).default("127.0.0.1"),
  PORT: z.coerce.number().int().min(1).max(65535).default(3000),
  LOG_LEVEL: z.enum(["fatal", "error", "warn", "info", "debug", "silent"]).default("info"),

  // Explicit provider selection: "none" is safe default so mock never activates silently.
  TRANSLATION_PROVIDER: z
    .enum(["mock", "none", "gemini", "openai-compatible", "ollama"])
    .default("none"),

  TRANSLATION_MAX_INPUT_LENGTH: z.coerce.number().int().min(10).max(5000).default(1000),
  TRANSLATION_TIMEOUT_MS: z.coerce.number().int().min(100).max(60000).default(15000),
  MAX_BODY_BYTES: z.coerce.number().int().min(1024).max(262144).default(32768),

  // Bounded retry policy for transient upstream errors (429 / 5xx / transient network).
  PROVIDER_MAX_RETRIES: z.coerce.number().int().min(0).max(3).default(2),
  PROVIDER_RETRY_BASE_DELAY_MS: z.coerce.number().int().min(50).max(5000).default(250),

  // Provider A: Google Gemini API (official REST generateContent endpoint)
  GEMINI_API_KEY: z.string().optional().default(""),
  GEMINI_MODEL: z.string().optional().default(""),
  GEMINI_BASE_URL: z
    .string()
    .trim()
    .url()
    .default("https://generativelanguage.googleapis.com/v1beta"),
  GEMINI_TIMEOUT_MS: z.coerce.number().int().min(100).max(60000).default(15000),
  GEMINI_MAX_OUTPUT_TOKENS: z.coerce.number().int().min(64).max(4096).default(1024),

  // Provider B: OpenAI-compatible Chat Completions API
  OPENAI_COMPATIBLE_API_KEY: z.string().optional().default(""),
  OPENAI_COMPATIBLE_BASE_URL: z.string().optional().default(""),
  OPENAI_COMPATIBLE_MODEL: z.string().optional().default(""),
  OPENAI_COMPATIBLE_TIMEOUT_MS: z.coerce.number().int().min(100).max(60000).default(15000),
  OPENAI_COMPATIBLE_MAX_OUTPUT_TOKENS: z.coerce.number().int().min(64).max(4096).default(1024),

  // Provider C: Ollama REST API (/api/chat) — local or self-hosted
  OLLAMA_BASE_URL: z.string().trim().url().default("http://127.0.0.1:11434"),
  OLLAMA_MODEL: z.string().optional().default(""),
  OLLAMA_API_KEY: z.string().optional().default(""),
  OLLAMA_TIMEOUT_MS: z.coerce.number().int().min(100).max(120000).default(30000),
  OLLAMA_MAX_OUTPUT_TOKENS: z.coerce.number().int().min(64).max(4096).default(1024),
  OLLAMA_NUM_CTX: z.coerce.number().int().min(512).max(8192).default(2048),
  OLLAMA_KEEP_ALIVE: z.string().trim().optional().default("10m"),

  RATE_LIMIT_MAX: z.coerce.number().int().min(1).max(10000).default(60),
  RATE_LIMIT_WINDOW_MS: z.coerce.number().int().min(1000).max(3600000).default(60000),
  TRUST_PROXY: BooleanStringSchema,

  AUTH_MODE: z.enum(["disabled", "public", "bearer"]).default("disabled"),
  // Comma-separated SHA-256 digests with UTC expiry in Unix seconds.
  MOBILE_SESSIONS: z.string().trim().max(8192).default("").transform((raw, ctx) => {
    if (!raw) return [];
    const entries = raw.split(",");
    if (entries.some(entry => !/^[a-f0-9]{64}:(?:[1-9]\d{9}(?::renew)?|never:renew)$/.test(entry))) {
      ctx.addIssue({ code: "custom", message: "Expected digest:expiry or digest:expiry:renew entries" });
      return z.NEVER;
    }
    return entries.map(entry => ({
      digest: Buffer.from(entry.slice(0, 64), "hex"),
      expiresAt: entry.endsWith(":never:renew") ? Infinity : Number(entry.slice(65, 75)) * 1000,
      renewable: entry.endsWith(":renew"),
    }));
  }),
  BACKEND_API_SECRET: z.string().optional().default(""),
});

export type AppConfig = z.infer<typeof EnvSchema>;

export const MIN_API_SECRET_LENGTH = 32;

export function resolveActiveProviderTimeoutMs(config: AppConfig): number {
  switch (config.TRANSLATION_PROVIDER) {
    case "gemini":
      return config.GEMINI_TIMEOUT_MS;
    case "openai-compatible":
      return config.OPENAI_COMPATIBLE_TIMEOUT_MS;
    case "ollama":
      return config.OLLAMA_TIMEOUT_MS;
    case "mock":
    case "none":
      return config.TRANSLATION_TIMEOUT_MS;
  }
}

export function loadConfig(rawEnv: Record<string, string | undefined> = process.env): AppConfig {
  const parsed = EnvSchema.safeParse(rawEnv);
  if (!parsed.success) {
    const issues = parsed.error.issues
      .map((issue) => `${issue.path.join(".") || "env"}: ${issue.message}`)
      .join("; ");
    throw new Error(`Invalid environment configuration: ${issues}`);
  }

  let config = parsed.data;

  // Production safety: never silently serve mock translations in production.
  if (config.NODE_ENV === "production" && config.TRANSLATION_PROVIDER === "mock") {
    throw new Error(
      "Invalid environment configuration: TRANSLATION_PROVIDER=mock is disallowed when NODE_ENV=production. Configure gemini, openai-compatible, or none."
    );
  }

  // Production safety: require explicit auth mode choice in production (public rate-limited or bearer).
  if (config.NODE_ENV === "production" && config.AUTH_MODE === "disabled") {
    throw new Error(
      "Invalid environment configuration: AUTH_MODE=disabled is disallowed when NODE_ENV=production. Configure AUTH_MODE=public (rate-limited keyless) or AUTH_MODE=bearer with a strong BACKEND_API_SECRET."
    );
  }

  if (config.AUTH_MODE === "bearer") {
    const trimmedSecret = config.BACKEND_API_SECRET.trim();
    if (trimmedSecret.length < MIN_API_SECRET_LENGTH) {
      throw new Error(
        `Invalid environment configuration: BACKEND_API_SECRET must be at least ${MIN_API_SECRET_LENGTH} characters when AUTH_MODE=bearer.`
      );
    }
    config = {
      ...config,
      BACKEND_API_SECRET: trimmedSecret,
    };
  }

  // Provider-specific fail-fast validation (never hardcode model names or keys).
  if (config.TRANSLATION_PROVIDER === "gemini") {
    const apiKey = config.GEMINI_API_KEY.trim();
    const model = config.GEMINI_MODEL.trim();
    if (!apiKey) {
      throw new Error(
        "Invalid environment configuration: GEMINI_API_KEY is required when TRANSLATION_PROVIDER=gemini."
      );
    }
    if (!model) {
      throw new Error(
        "Invalid environment configuration: GEMINI_MODEL is required when TRANSLATION_PROVIDER=gemini."
      );
    }
    if (!isValidHttpUrl(config.GEMINI_BASE_URL)) {
      throw new Error(
        "Invalid environment configuration: GEMINI_BASE_URL must be a valid http(s) URL."
      );
    }
    config = {
      ...config,
      GEMINI_API_KEY: apiKey,
      GEMINI_MODEL: model,
      GEMINI_BASE_URL: stripTrailingSlash(config.GEMINI_BASE_URL),
    };
  }

  if (config.TRANSLATION_PROVIDER === "openai-compatible") {
    const apiKey = config.OPENAI_COMPATIBLE_API_KEY.trim();
    const baseUrl = config.OPENAI_COMPATIBLE_BASE_URL.trim();
    const model = config.OPENAI_COMPATIBLE_MODEL.trim();
    if (!apiKey) {
      throw new Error(
        "Invalid environment configuration: OPENAI_COMPATIBLE_API_KEY is required when TRANSLATION_PROVIDER=openai-compatible."
      );
    }
    if (!baseUrl || !isValidHttpUrl(baseUrl)) {
      throw new Error(
        "Invalid environment configuration: OPENAI_COMPATIBLE_BASE_URL must be a valid http(s) URL when TRANSLATION_PROVIDER=openai-compatible."
      );
    }
    if (!model) {
      throw new Error(
        "Invalid environment configuration: OPENAI_COMPATIBLE_MODEL is required when TRANSLATION_PROVIDER=openai-compatible."
      );
    }
    config = {
      ...config,
      OPENAI_COMPATIBLE_API_KEY: apiKey,
      OPENAI_COMPATIBLE_BASE_URL: stripTrailingSlash(baseUrl),
      OPENAI_COMPATIBLE_MODEL: model,
    };
  }

  if (config.TRANSLATION_PROVIDER === "ollama") {
    const model = config.OLLAMA_MODEL.trim();
    if (!model) {
      throw new Error(
        "Invalid environment configuration: OLLAMA_MODEL is required when TRANSLATION_PROVIDER=ollama."
      );
    }
    if (!isValidHttpUrl(config.OLLAMA_BASE_URL)) {
      throw new Error(
        "Invalid environment configuration: OLLAMA_BASE_URL must be a valid http(s) URL."
      );
    }
    const keepAlive = config.OLLAMA_KEEP_ALIVE.trim();
    if (keepAlive && !isSafeOllamaKeepAlive(keepAlive)) {
      throw new Error(
        "Invalid environment configuration: OLLAMA_KEEP_ALIVE must be a finite non-negative duration up to 60m (e.g. '0', '5m', '10m', '300s')."
      );
    }
    config = {
      ...config,
      OLLAMA_MODEL: model,
      OLLAMA_BASE_URL: stripTrailingSlash(config.OLLAMA_BASE_URL),
      OLLAMA_API_KEY: config.OLLAMA_API_KEY.trim(),
      OLLAMA_KEEP_ALIVE: keepAlive,
    };
  }

  return config;
}

const MAX_OLLAMA_KEEP_ALIVE_SECONDS = 3600;

function isSafeOllamaKeepAlive(value: string): boolean {
  if (value === "0") {
    return true;
  }
  const match = /^([1-9]\d*)(s|m|h)?$/.exec(value);
  if (!match) {
    return false;
  }
  const amount = Number(match[1]);
  const unit = match[2] ?? "s";
  const seconds = unit === "h" ? amount * 3600 : unit === "m" ? amount * 60 : amount;
  return Number.isFinite(seconds) && seconds <= MAX_OLLAMA_KEEP_ALIVE_SECONDS;
}

function isValidHttpUrl(value: string): boolean {
  try {
    const parsed = new URL(value);
    return parsed.protocol === "https:" || parsed.protocol === "http:";
  } catch {
    return false;
  }
}

function stripTrailingSlash(value: string): string {
  return value.replace(/\/+$/, "");
}
