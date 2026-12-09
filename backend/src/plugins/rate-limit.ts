import type { FastifyRequest, preHandlerHookHandler } from "fastify";
import { AppError } from "../utils/errors.js";

export interface RateLimitOptions {
  windowMs: number;
  maxRequests: number;
  now?: () => number;
  maxBuckets?: number;
}

export interface RateLimitDecision {
  allowed: boolean;
  limit: number;
  remaining: number;
  resetEpochSeconds: number;
  retryAfterSeconds?: number;
}

interface Bucket {
  count: number;
  resetAt: number;
}

/**
 * In-memory fixed-window per-client rate limiter.
 *
 * SCALING LIMITATION:
 * Suitable for single-instance development and MVP deployments only. Horizontally scaled
 * multi-instance production deployments MUST use a shared store (e.g., Redis) so rate limits
 * are enforced consistently across replicas.
 */
export class InMemoryFixedWindowRateLimiter {
  private readonly buckets = new Map<string, Bucket>();
  private readonly windowMs: number;
  private readonly maxRequests: number;
  private readonly now: () => number;
  private readonly maxBuckets: number;

  constructor(options: RateLimitOptions) {
    this.windowMs = options.windowMs;
    this.maxRequests = options.maxRequests;
    this.now = options.now ?? (() => Date.now());
    this.maxBuckets = options.maxBuckets ?? 5000;
  }

  public check(clientKey: string): RateLimitDecision {
    const currentTime = this.now();

    const existing = this.buckets.get(clientKey);
    if (!existing || existing.resetAt <= currentTime) {
      if (existing) {
        this.buckets.delete(clientKey);
      }
      // Fixed windows expire in insertion order. Remove only enough to admit this client.
      if (this.buckets.size >= this.maxBuckets) {
        const oldest = this.buckets.entries().next().value;
        if (oldest && oldest[1].resetAt > currentTime) {
          const resetAt = oldest[1].resetAt;
          return {
            allowed: false,
            limit: this.maxRequests,
            remaining: 0,
            resetEpochSeconds: Math.ceil(resetAt / 1000),
            retryAfterSeconds: Math.ceil((resetAt - currentTime) / 1000),
          };
        }
        if (oldest) {
          this.buckets.delete(oldest[0]);
        }
      }
      const fresh: Bucket = {
        count: 1,
        resetAt: currentTime + this.windowMs,
      };
      this.buckets.set(clientKey, fresh);
      return {
        allowed: true,
        limit: this.maxRequests,
        remaining: Math.max(0, this.maxRequests - 1),
        resetEpochSeconds: Math.ceil(fresh.resetAt / 1000),
      };
    }

    existing.count += 1;
    const remaining = Math.max(0, this.maxRequests - existing.count);
    const resetEpochSeconds = Math.ceil(existing.resetAt / 1000);

    if (existing.count > this.maxRequests) {
      const retryAfterSeconds = Math.max(1, Math.ceil((existing.resetAt - currentTime) / 1000));
      return {
        allowed: false,
        limit: this.maxRequests,
        remaining: 0,
        resetEpochSeconds,
        retryAfterSeconds,
      };
    }

    return {
      allowed: true,
      limit: this.maxRequests,
      remaining,
      resetEpochSeconds,
    };
  }
}

/**
 * Resolves the rate-limit client key without trusting spoofable X-Forwarded-For headers
 * unless Fastify's `trustProxy` is explicitly enabled via `TRUST_PROXY=true`.
 */
export function resolveRateLimitKey(request: FastifyRequest, trustProxy: boolean): string {
  if (trustProxy && request.ip) {
    return request.ip;
  }
  return request.socket.remoteAddress || request.ip || "unknown";
}

export function createRateLimitPreHandler(
  limiter: InMemoryFixedWindowRateLimiter,
  trustProxy: boolean
): preHandlerHookHandler {
  return async function rateLimitPreHandler(request, reply) {
    const clientKey = resolveRateLimitKey(request, trustProxy);
    const decision = limiter.check(clientKey);

    reply.header("X-RateLimit-Limit", String(decision.limit));
    reply.header("X-RateLimit-Remaining", String(decision.remaining));
    reply.header("X-RateLimit-Reset", String(decision.resetEpochSeconds));

    if (!decision.allowed) {
      const retryAfter = decision.retryAfterSeconds ?? 1;
      reply.header("Retry-After", String(retryAfter));
      throw new AppError(
        429,
        "RATE_LIMIT_EXCEEDED",
        "Too many translation requests. Please retry shortly.",
        retryAfter
      );
    }
  };
}
