import { describe, expect, it } from "vitest";
import { z } from "zod";
import { mapErrorToPublicResponse } from "../../src/middleware/error-handler.js";
import { AppError } from "../../src/utils/errors.js";

describe("mapErrorToPublicResponse", () => {
  it("preserves AppError statusCode, code, message, and retryAfterSeconds", () => {
    const mapped = mapErrorToPublicResponse(
      new AppError(429, "RATE_LIMIT_EXCEEDED", "Too many requests.", 15)
    );
    expect(mapped).toEqual({
      statusCode: 429,
      code: "RATE_LIMIT_EXCEEDED",
      message: "Too many requests.",
      retryAfterSeconds: 15,
    });
  });

  it("maps ZodError to 400 VALIDATION_ERROR", () => {
    const parsed = z.object({ text: z.string() }).safeParse({ text: 123 });
    expect(parsed.success).toBe(false);
    if (!parsed.success) {
      const mapped = mapErrorToPublicResponse(parsed.error);
      expect(mapped.statusCode).toBe(400);
      expect(mapped.code).toBe("VALIDATION_ERROR");
      expect(mapped.message).toContain("text:");
    }
  });

  it("maps Fastify JSON, payload-too-large, and media-type errors", () => {
    expect(
      mapErrorToPublicResponse({ code: "FST_ERR_CTP_INVALID_JSON_BODY", statusCode: 400 })
    ).toMatchObject({ statusCode: 400, code: "INVALID_JSON" });

    expect(
      mapErrorToPublicResponse({ code: "FST_ERR_CTP_BODY_TOO_LARGE", statusCode: 413 })
    ).toMatchObject({ statusCode: 413, code: "PAYLOAD_TOO_LARGE" });

    expect(
      mapErrorToPublicResponse({ code: "FST_ERR_CTP_INVALID_MEDIA_TYPE", statusCode: 415 })
    ).toMatchObject({ statusCode: 415, code: "UNSUPPORTED_MEDIA_TYPE" });
  });

  it("masks unknown internal errors without leaking internal paths or stack traces", () => {
    const mapped = mapErrorToPublicResponse(
      new Error("ECONNREFUSED /etc/secrets/key.pem at line 42")
    );
    expect(mapped).toEqual({
      statusCode: 500,
      code: "INTERNAL_SERVER_ERROR",
      message: "An unexpected server error occurred.",
    });
  });
});
