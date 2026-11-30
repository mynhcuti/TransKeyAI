import { describe, expect, it } from "vitest";
import {
  createStructuredLogger,
  REDACTED_VALUE,
  redactLogValue,
  type StructuredLogRecord,
} from "../../src/utils/logger.js";

describe("Structured logging redaction", () => {
  it("redacts user text, translations, bodies, and auth credentials recursively", () => {
    const redacted = redactLogValue({
      requestId: "req-1",
      statusCode: 200,
      text: "Tin nhắn nhạy cảm",
      sourceText: "Xin chào",
      translated_text: "你好",
      authorization: "Bearer super-secret",
      nested: {
        apiKey: "AIza-fake-key",
        password: "secret",
        safeField: "ok",
      },
    }) as Record<string, unknown>;

    expect(redacted.requestId).toBe("req-1");
    expect(redacted.statusCode).toBe(200);
    expect(redacted.text).toBe(REDACTED_VALUE);
    expect(redacted.sourceText).toBe(REDACTED_VALUE);
    expect(redacted.translated_text).toBe(REDACTED_VALUE);
    expect(redacted.authorization).toBe(REDACTED_VALUE);
    expect((redacted.nested as Record<string, unknown>).apiKey).toBe(REDACTED_VALUE);
    expect((redacted.nested as Record<string, unknown>).password).toBe(REDACTED_VALUE);
    expect((redacted.nested as Record<string, unknown>).safeField).toBe("ok");
  });

  it("enforces minimum log level and emits redacted records", () => {
    const captured: StructuredLogRecord[] = [];
    const logger = createStructuredLogger("warn", (record) => captured.push(record));

    logger.log("info", "ignored_info", { requestId: "req-0" });
    logger.log("warn", "rate_limited", {
      requestId: "req-2",
      authorization: "Bearer secret-token",
      textLength: 42,
    });

    expect(captured).toHaveLength(1);
    expect(captured[0]?.event).toBe("rate_limited");
    expect(captured[0]?.textLength).toBe(42);
    expect(JSON.stringify(captured[0])).not.toContain("secret-token");
  });
});
