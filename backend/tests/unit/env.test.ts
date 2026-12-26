import { describe, expect, it } from "vitest";
import { loadConfig, MIN_API_SECRET_LENGTH } from "../../src/config/env.js";

describe("loadConfig (environment validation)", () => {
  it("loads safe development defaults when env is minimal", () => {
    const config = loadConfig({});
    expect(config.NODE_ENV).toBe("development");
    expect(config.PORT).toBe(3000);
    expect(config.TRANSLATION_PROVIDER).toBe("none");
    expect(config.AUTH_MODE).toBe("disabled");
    expect(config.TRUST_PROXY).toBe(false);
    expect(config.TRANSLATION_MAX_INPUT_LENGTH).toBe(1000);
  });

  it("allows explicit mock provider and disabled auth in development and test", () => {
    const devConfig = loadConfig({
      NODE_ENV: "development",
      TRANSLATION_PROVIDER: "mock",
      AUTH_MODE: "disabled",
    });
    expect(devConfig.TRANSLATION_PROVIDER).toBe("mock");
    expect(devConfig.AUTH_MODE).toBe("disabled");
  });

  it("rejects mock provider when NODE_ENV=production", () => {
    expect(() =>
      loadConfig({
        NODE_ENV: "production",
        TRANSLATION_PROVIDER: "mock",
        AUTH_MODE: "bearer",
        BACKEND_API_SECRET: "a".repeat(MIN_API_SECRET_LENGTH),
      })
    ).toThrow(/TRANSLATION_PROVIDER=mock is disallowed/);
  });

  it("rejects disabled auth when NODE_ENV=production", () => {
    expect(() =>
      loadConfig({
        NODE_ENV: "production",
        TRANSLATION_PROVIDER: "none",
        AUTH_MODE: "disabled",
      })
    ).toThrow(/AUTH_MODE=disabled is disallowed/);
  });

  it("allows explicit public rate-limited auth in production without BACKEND_API_SECRET", () => {
    const prodPublic = loadConfig({
      NODE_ENV: "production",
      TRANSLATION_PROVIDER: "none",
      AUTH_MODE: "public",
      TRUST_PROXY: "true",
    });
    expect(prodPublic.NODE_ENV).toBe("production");
    expect(prodPublic.AUTH_MODE).toBe("public");
    expect(prodPublic.BACKEND_API_SECRET).toBe("");
  });

  it("rejects short or missing BACKEND_API_SECRET when AUTH_MODE=bearer", () => {
    expect(() =>
      loadConfig({
        NODE_ENV: "development",
        AUTH_MODE: "bearer",
        BACKEND_API_SECRET: "too-short",
      })
    ).toThrow(/at least 32 characters/);
  });

  it("accepts safe production config with bearer auth and fail-closed provider", () => {
    const secret = "s".repeat(40);
    const prodConfig = loadConfig({
      NODE_ENV: "production",
      TRANSLATION_PROVIDER: "none",
      AUTH_MODE: "bearer",
      BACKEND_API_SECRET: secret,
      TRUST_PROXY: "true",
    });
    expect(prodConfig.NODE_ENV).toBe("production");
    expect(prodConfig.TRANSLATION_PROVIDER).toBe("none");
    expect(prodConfig.AUTH_MODE).toBe("bearer");
    expect(prodConfig.BACKEND_API_SECRET).toBe(secret);
    expect(prodConfig.TRUST_PROXY).toBe(true);
  });

  it("rejects out-of-range numeric settings", () => {
    expect(() => loadConfig({ PORT: "99999" })).toThrow(/Invalid environment configuration/);
    expect(() => loadConfig({ TRANSLATION_MAX_INPUT_LENGTH: "5" })).toThrow(
      /Invalid environment configuration/
    );
  });

  it("validates Gemini provider requirements and fails fast when key or model is missing", () => {
    expect(() =>
      loadConfig({
        NODE_ENV: "development",
        TRANSLATION_PROVIDER: "gemini",
        GEMINI_MODEL: "gemini-2.5-flash-lite",
      })
    ).toThrow(/GEMINI_API_KEY is required/);

    expect(() =>
      loadConfig({
        NODE_ENV: "development",
        TRANSLATION_PROVIDER: "gemini",
        GEMINI_API_KEY: "test-gemini-key",
      })
    ).toThrow(/GEMINI_MODEL is required/);

    const validGemini = loadConfig({
      NODE_ENV: "production",
      TRANSLATION_PROVIDER: "gemini",
      GEMINI_API_KEY: "test-gemini-key",
      GEMINI_MODEL: "gemini-2.5-flash-lite",
      GEMINI_TIMEOUT_MS: "12000",
      AUTH_MODE: "bearer",
      BACKEND_API_SECRET: "s".repeat(40),
    });
    expect(validGemini.TRANSLATION_PROVIDER).toBe("gemini");
    expect(validGemini.GEMINI_MODEL).toBe("gemini-2.5-flash-lite");
    expect(validGemini.GEMINI_TIMEOUT_MS).toBe(12000);
  });

  it("validates OpenAI-compatible provider requirements and fails fast on missing fields", () => {
    expect(() =>
      loadConfig({
        NODE_ENV: "development",
        TRANSLATION_PROVIDER: "openai-compatible",
        OPENAI_COMPATIBLE_BASE_URL: "https://api.openai.com/v1",
        OPENAI_COMPATIBLE_MODEL: "gpt-4o-mini",
      })
    ).toThrow(/OPENAI_COMPATIBLE_API_KEY is required/);

    expect(() =>
      loadConfig({
        NODE_ENV: "development",
        TRANSLATION_PROVIDER: "openai-compatible",
        OPENAI_COMPATIBLE_API_KEY: "sk-test",
        OPENAI_COMPATIBLE_MODEL: "gpt-4o-mini",
      })
    ).toThrow(/OPENAI_COMPATIBLE_BASE_URL must be a valid/);

    expect(() =>
      loadConfig({
        NODE_ENV: "development",
        TRANSLATION_PROVIDER: "openai-compatible",
        OPENAI_COMPATIBLE_API_KEY: "sk-test",
        OPENAI_COMPATIBLE_BASE_URL: "https://api.openai.com/v1",
      })
    ).toThrow(/OPENAI_COMPATIBLE_MODEL is required/);

    const validOpenAI = loadConfig({
      NODE_ENV: "production",
      TRANSLATION_PROVIDER: "openai-compatible",
      OPENAI_COMPATIBLE_API_KEY: "sk-test",
      OPENAI_COMPATIBLE_BASE_URL: "https://api.openai.com/v1/",
      OPENAI_COMPATIBLE_MODEL: "gpt-4o-mini",
      AUTH_MODE: "bearer",
      BACKEND_API_SECRET: "s".repeat(40),
    });
    expect(validOpenAI.TRANSLATION_PROVIDER).toBe("openai-compatible");
    expect(validOpenAI.OPENAI_COMPATIBLE_BASE_URL).toBe("https://api.openai.com/v1");
  });

  it("validates Ollama provider requirements (model required, API key optional for local Ollama)", () => {
    expect(() =>
      loadConfig({
        NODE_ENV: "development",
        TRANSLATION_PROVIDER: "ollama",
      })
    ).toThrow(/OLLAMA_MODEL is required/);

    const localOllama = loadConfig({
      NODE_ENV: "development",
      TRANSLATION_PROVIDER: "ollama",
      OLLAMA_MODEL: "qwen2.5:7b",
    });
    expect(localOllama.TRANSLATION_PROVIDER).toBe("ollama");
    expect(localOllama.OLLAMA_BASE_URL).toBe("http://127.0.0.1:11434");
    expect(localOllama.OLLAMA_MODEL).toBe("qwen2.5:7b");
    expect(localOllama.OLLAMA_API_KEY).toBe("");
    expect(localOllama.OLLAMA_TIMEOUT_MS).toBe(30000);
    expect(localOllama.OLLAMA_NUM_CTX).toBe(2048);
    expect(localOllama.OLLAMA_KEEP_ALIVE).toBe("10m");

    expect(() =>
      loadConfig({
        NODE_ENV: "development",
        TRANSLATION_PROVIDER: "ollama",
        OLLAMA_MODEL: "qwen2.5:7b",
        OLLAMA_KEEP_ALIVE: "-1",
      })
    ).toThrow(/OLLAMA_KEEP_ALIVE/);

    expect(() =>
      loadConfig({
        NODE_ENV: "development",
        TRANSLATION_PROVIDER: "ollama",
        OLLAMA_MODEL: "qwen2.5:7b",
        OLLAMA_KEEP_ALIVE: "2h",
      })
    ).toThrow(/OLLAMA_KEEP_ALIVE/);
  });
});
