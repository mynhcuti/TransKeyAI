import { z } from "zod";

const EnvSchema = z.object({
  NODE_ENV: z.enum(["development", "test", "production"]).default("development"),
  PORT: z.coerce.number().int().min(1).max(65535).default(3000),
  HOST: z.string().min(1).default("0.0.0.0"),

  MAX_TEXT_LENGTH: z.coerce.number().int().min(10).max(5000).default(1000),
  PROVIDER_TIMEOUT_MS: z.coerce.number().int().min(500).max(60000).default(12000),
  RATE_LIMIT_WINDOW_MS: z.coerce.number().int().min(1000).max(3600000).default(60000),
  RATE_LIMIT_MAX_REQUESTS: z.coerce.number().int().min(1).max(10000).default(60),

  TRANSLATION_PROVIDER: z.enum(["mock", "gemini", "openai"]).default("mock"),

  GEMINI_API_KEY: z.string().optional().default(""),
  GEMINI_MODEL: z.string().min(1).default("gemini-2.5-flash"),
  GEMINI_BASE_URL: z.string().url().default("https://generativelanguage.googleapis.com/v1beta"),

  OPENAI_API_KEY: z.string().optional().default(""),
  OPENAI_MODEL: z.string().min(1).default("gpt-4o-mini"),
  OPENAI_BASE_URL: z.string().url().default("https://api.openai.com/v1"),
});

export type AppConfig = z.infer<typeof EnvSchema>;

export function loadConfig(rawEnv: Record<string, string | undefined> = process.env): AppConfig {
  const parsed = EnvSchema.safeParse(rawEnv);
  if (!parsed.success) {
    const issues = parsed.error.issues
      .map((issue) => `${issue.path.join(".")}: ${issue.message}`)
      .join("; ");
    throw new Error(`Invalid environment configuration: ${issues}`);
  }

  const config = parsed.data;

  if (config.TRANSLATION_PROVIDER === "gemini" && !config.GEMINI_API_KEY.trim()) {
    throw new Error("GEMINI_API_KEY is required when TRANSLATION_PROVIDER=gemini");
  }
  if (config.TRANSLATION_PROVIDER === "openai" && !config.OPENAI_API_KEY.trim()) {
    throw new Error("OPENAI_API_KEY is required when TRANSLATION_PROVIDER=openai");
  }

  return config;
}
