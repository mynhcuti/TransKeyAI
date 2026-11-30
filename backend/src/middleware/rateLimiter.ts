import type { NextFunction, Request, Response } from "express";
import { AppError } from "../types/translation.js";

export interface RateLimiterOptions {
  windowMs: number;
  maxRequests: number;
  now?: () => number;
}

interface Bucket {
  count: number;
  resetAt: number;
}

/**
 * Simple in-memory per-IP fixed-window rate limiter with standard headers.
 * Suitable for single-instance MVP deployments; swap for Redis-backed store when horizontally scaling.
 */
export function createRateLimiter(options: RateLimiterOptions) {
  const buckets = new Map<string, Bucket>();
  const now = options.now ?? (() => Date.now());

  return function rateLimiter(req: Request, res: Response, next: NextFunction): void {
    const currentTime = now();

    // Opportunistic pruning when map grows large
    if (buckets.size > 5000) {
      for (const [key, bucket] of buckets) {
        if (bucket.resetAt <= currentTime) {
          buckets.delete(key);
        }
      }
    }

    const clientKey = req.ip || req.socket.remoteAddress || "unknown";
    const existing = buckets.get(clientKey);

    if (!existing || existing.resetAt <= currentTime) {
      const fresh: Bucket = {
        count: 1,
        resetAt: currentTime + options.windowMs,
      };
      buckets.set(clientKey, fresh);
      res.setHeader("X-RateLimit-Limit", String(options.maxRequests));
      res.setHeader("X-RateLimit-Remaining", String(Math.max(0, options.maxRequests - 1)));
      res.setHeader("X-RateLimit-Reset", String(Math.ceil(fresh.resetAt / 1000)));
      next();
      return;
    }

    existing.count += 1;
    const remaining = Math.max(0, options.maxRequests - existing.count);
    res.setHeader("X-RateLimit-Limit", String(options.maxRequests));
    res.setHeader("X-RateLimit-Remaining", String(remaining));
    res.setHeader("X-RateLimit-Reset", String(Math.ceil(existing.resetAt / 1000)));

    if (existing.count > options.maxRequests) {
      const retryAfterSeconds = Math.max(1, Math.ceil((existing.resetAt - currentTime) / 1000));
      res.setHeader("Retry-After", String(retryAfterSeconds));
      next(
        new AppError(
          429,
          "RATE_LIMIT_EXCEEDED",
          "Too many translation requests. Please try again shortly.",
          retryAfterSeconds
        )
      );
      return;
    }

    next();
  };
}
