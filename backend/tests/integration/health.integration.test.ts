import { describe, expect, it } from "vitest";
import { buildApp } from "../../src/app.js";
import { loadConfig } from "../../src/config/env.js";

describe("Health endpoints integration", () => {
  it("GET /health and GET /v1/health report mock availability and security headers", async () => {
    const app = buildApp({
      config: loadConfig({
        NODE_ENV: "test",
        TRANSLATION_PROVIDER: "mock",
        AUTH_MODE: "bearer",
        BACKEND_API_SECRET: "x".repeat(40),
        LOG_LEVEL: "silent",
      }),
    });

    try {
      const resRoot = await app.inject({ method: "GET", url: "/health" });
      expect(resRoot.statusCode).toBe(200);
      expect(resRoot.headers["x-request-id"]).toBeTruthy();
      expect(resRoot.headers["x-content-type-options"]).toBe("nosniff");
      expect(resRoot.headers["x-frame-options"]).toBe("DENY");
      expect(resRoot.headers["cache-control"]).toBe("no-store");
      expect(resRoot.headers["x-powered-by"]).toBeUndefined();

      const body = resRoot.json();
      expect(body.status).toBe("ok");
      expect(body.service).toBe("transkey-ai-backend");
      expect(body.version).toBe("v1");
      expect(body.translation_available).toBe(true);
      expect(body.provider_mode).toBe("mock");
      expect(JSON.stringify(body)).not.toContain("xxxx");

      const resV1 = await app.inject({ method: "GET", url: "/v1/health" });
      expect(resV1.statusCode).toBe(200);
      expect(resV1.json().provider_mode).toBe("mock");
    } finally {
      await app.close();
    }
  });

  it("reports unconfigured status when TRANSLATION_PROVIDER=none", async () => {
    const app = buildApp({
      config: loadConfig({
        NODE_ENV: "test",
        TRANSLATION_PROVIDER: "none",
        LOG_LEVEL: "silent",
      }),
    });

    try {
      const res = await app.inject({ method: "GET", url: "/health" });
      expect(res.statusCode).toBe(200);
      expect(res.json().translation_available).toBe(false);
      expect(res.json().provider_mode).toBe("unconfigured");
    } finally {
      await app.close();
    }
  });
});
