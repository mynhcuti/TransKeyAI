import type { FastifyRequest } from "fastify";
import { describe, expect, it } from "vitest";
import {
  InMemoryFixedWindowRateLimiter,
  resolveRateLimitKey,
} from "../../src/plugins/rate-limit.js";

describe("InMemoryFixedWindowRateLimiter", () => {
  it("preserves existing quotas at capacity and reuses expired slots", () => {
    let now = 1000;
    const limiter = new InMemoryFixedWindowRateLimiter({
      maxRequests: 2, maxBuckets: 1, windowMs: 1000, now: () => now,
    });
    expect(limiter.check("first").allowed).toBe(true);
    expect(limiter.check("second")).toMatchObject({ allowed: false, retryAfterSeconds: 1 });
    expect(limiter.check("first").allowed).toBe(true);
    expect(limiter.check("first").allowed).toBe(false);
    now += 1000;
    expect(limiter.check("second").allowed).toBe(true);
  });

  it("allows requests within window, blocks overflow with Retry-After, and resets after window", () => {
    let now = 1_700_000_000_000;
    const limiter = new InMemoryFixedWindowRateLimiter({
      maxRequests: 2,
      windowMs: 10_000,
      now: () => now,
    });

    const first = limiter.check("10.0.0.1");
    expect(first.allowed).toBe(true);
    expect(first.remaining).toBe(1);

    const second = limiter.check("10.0.0.1");
    expect(second.allowed).toBe(true);
    expect(second.remaining).toBe(0);

    const third = limiter.check("10.0.0.1");
    expect(third.allowed).toBe(false);
    expect(third.remaining).toBe(0);
    expect(third.retryAfterSeconds).toBe(10);

    // Independent client is unaffected
    expect(limiter.check("10.0.0.2").allowed).toBe(true);

    // Advance past window -> resets cleanly
    now += 10_001;
    const afterReset = limiter.check("10.0.0.1");
    expect(afterReset.allowed).toBe(true);
    expect(afterReset.remaining).toBe(1);
  });

  it("ignores forwarded IP when trustProxy is false", () => {
    const mockRequest = {
      ip: "203.0.113.99",
      socket: { remoteAddress: "127.0.0.1" },
    } as unknown as FastifyRequest;

    expect(resolveRateLimitKey(mockRequest, false)).toBe("127.0.0.1");
    expect(resolveRateLimitKey(mockRequest, true)).toBe("203.0.113.99");
  });
});
