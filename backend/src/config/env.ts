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
  TRANSLATION_PROVIDER: z.enum(["mock", "none"]).default("none"),

  TRANSLATION_MAX_INPUT_LENGTH: z.coerce.number().int().min(10).max(5000).default(1000),
  TRANSLATION_TIMEOUT_MS: z.coerce.number().int().min(100).max(60000).default(12000),
  MAX_BODY_BYTES: z.coerce.number().int().min(1024).max(262144).default(32768),

  RATE_LIMIT_MAX: z.coerce.number().int().min(1).max(10000).default(60),
  RATE_LIMIT_WINDOW_MS: z.coerce.number().int().min(1000).max(3600000).default(60000),
  TRUST_PROXY: BooleanStringSchema,

  AUTH_MODE: z.enum(["disabled", "bearer"]).default("disabled"),
  BACKEND_API_SECRET: z.string().optional().default(""),
});

export type AppConfig = z.infer<typeof EnvSchema>;

export const MIN_API_SECRET_LENGTH = 32;

export function loadConfig(rawEnv: Record<string, string | undefined> = process.env): AppConfig {
  const parsed = EnvSchema.safeParse(rawEnv);
  if (!parsed.success) {
    const issues = parsed.error.issues
      .map((issue) => `${issue.path.join(".") || "env"}: ${issue.message}`)
      .join("; ");
    throw new Error(`Invalid environment configuration: ${issues}`);
  }

  const config = parsed.data;

  // Production safety: never silently serve mock translations in production.
  if (config.NODE_ENV === "production" && config.TRANSLATION_PROVIDER === "mock") {
    throw new Error(
      "Invalid environment configuration: TRANSLATION_PROVIDER=mock is disallowed when NODE_ENV=production. Use TRANSLATION_PROVIDER=none until a production AI provider is configured in Milestone 5."
    );
  }

  // Production safety: require explicit authentication in production.
  if (config.NODE_ENV === "production" && config.AUTH_MODE === "disabled") {
    throw new Error(
      "Invalid environment configuration: AUTH_MODE=disabled is disallowed when NODE_ENV=production. Configure AUTH_MODE=bearer with a strong BACKEND_API_SECRET."
    );
  }

  if (config.AUTH_MODE === "bearer") {
    const trimmedSecret = config.BACKEND_API_SECRET.trim();
    if (trimmedSecret.length < MIN_API_SECRET_LENGTH) {
      throw new Error(
        `Invalid environment configuration: BACKEND_API_SECRET must be at least ${MIN_API_SECRET_LENGTH} characters when AUTH_MODE=bearer.`
      );
    }
    return {
      ...config,
      BACKEND_API_SECRET: trimmedSecret,
    };
  }

  return config;
}
