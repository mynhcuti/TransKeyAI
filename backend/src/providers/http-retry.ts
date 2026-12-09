import { AppError } from "../utils/errors.js";

export interface RetryPolicyOptions {
  maxRetries: number;
  baseDelayMs: number;
  maxDelayMs?: number;
  sleep?: (ms: number, signal: AbortSignal) => Promise<void>;
  random?: () => number;
}

export interface RetryableAttemptError {
  retryable: boolean;
  appError: AppError;
}

export class ProviderAttemptError extends Error {
  public readonly retryable: boolean;
  public readonly appError: AppError;

  constructor(appError: AppError, retryable: boolean) {
    super(appError.message);
    this.name = "ProviderAttemptError";
    this.appError = appError;
    this.retryable = retryable;
  }
}

/**
 * Executes a provider HTTP call with bounded retries, exponential backoff, jitter,
 * and strict AbortSignal compliance. Never retries permanent failures (4xx auth/validation/quota).
 */
export async function executeWithBoundedRetry<T>(
  operation: () => Promise<T>,
  signal: AbortSignal,
  policy: RetryPolicyOptions
): Promise<T> {
  const sleepFn = policy.sleep ?? abortableSleep;
  const randomFn = policy.random ?? Math.random;
  const maxDelayMs = policy.maxDelayMs ?? 4000;
  const totalAttempts = 1 + Math.max(0, policy.maxRetries);

  let lastError: unknown;

  for (let attempt = 0; attempt < totalAttempts; attempt += 1) {
    if (signal.aborted) {
      throw new DOMException("Aborted", "AbortError");
    }

    try {
      return await operation();
    } catch (error: unknown) {
      lastError = error;

      if (signal.aborted || isAbortError(error)) {
        throw error;
      }

      const isLastAttempt = attempt >= totalAttempts - 1;
      if (isLastAttempt) {
        break;
      }

      if (error instanceof ProviderAttemptError) {
        if (!error.retryable) {
          throw error.appError;
        }
        const retryAfterMs =
          error.appError.retryAfterSeconds !== undefined
            ? error.appError.retryAfterSeconds * 1000
            : undefined;
        if (retryAfterMs !== undefined && retryAfterMs > maxDelayMs) {
          throw error.appError;
        }
        const backoffMs = computeBackoffDelayMs(
          attempt,
          policy.baseDelayMs,
          maxDelayMs,
          retryAfterMs,
          randomFn
        );
        await sleepFn(backoffMs, signal);
        continue;
      }

      // Non-retryable domain error
      if (error instanceof AppError) {
        throw error;
      }

      // Network / transient fetch failure -> bounded retry
      const backoffMs = computeBackoffDelayMs(
        attempt,
        policy.baseDelayMs,
        maxDelayMs,
        undefined,
        randomFn
      );
      await sleepFn(backoffMs, signal);
    }
  }

  if (lastError instanceof ProviderAttemptError) {
    throw lastError.appError;
  }
  throw lastError;
}

export function parseRetryAfterHeader(headerValue: string | null): number | undefined {
  if (!headerValue) {
    return undefined;
  }
  const asSeconds = Number(headerValue.trim());
  if (Number.isFinite(asSeconds) && asSeconds > 0) {
    return Math.min(Number.MAX_SAFE_INTEGER, Math.ceil(asSeconds));
  }
  const parsedDate = Date.parse(headerValue);
  if (!Number.isNaN(parsedDate)) {
    const diffSeconds = Math.ceil((parsedDate - Date.now()) / 1000);
    if (diffSeconds > 0) {
      return diffSeconds;
    }
  }
  return undefined;
}

export function mapUpstreamHttpError(
  statusCode: number,
  retryAfterHeader: string | null,
  rawErrorHint: string
): ProviderAttemptError {
  const retryAfterSeconds = parseRetryAfterHeader(retryAfterHeader);
  const lowerHint = rawErrorHint.toLowerCase();

  if (statusCode === 401 || statusCode === 403) {
    return new ProviderAttemptError(
      new AppError(
        502,
        "PROVIDER_AUTH_FAILED",
        "Translation provider authentication failed. Check server provider credentials."
      ),
      false
    );
  }

  if (statusCode === 429) {
    const isQuotaExhausted =
      lowerHint.includes("insufficient_quota") ||
      lowerHint.includes("billing") ||
      lowerHint.includes("exceeded your current quota") ||
      lowerHint.includes("resource_exhausted_daily");

    if (isQuotaExhausted) {
      return new ProviderAttemptError(
        new AppError(
          503,
          "PROVIDER_QUOTA_EXCEEDED",
          "Translation provider quota exceeded. Please try again later."
        ),
        false
      );
    }

    return new ProviderAttemptError(
      new AppError(
        429,
        "PROVIDER_RATE_LIMITED",
        "Translation provider is temporarily rate limited. Please retry shortly.",
        retryAfterSeconds
      ),
      true
    );
  }

  if (statusCode === 408 || statusCode === 504) {
    return new ProviderAttemptError(
      new AppError(
        504,
        "PROVIDER_TIMEOUT",
        "Translation provider timed out. Please retry."
      ),
      true
    );
  }

  if (statusCode === 500 || statusCode === 502 || statusCode === 503) {
    return new ProviderAttemptError(
      new AppError(
        502,
        "PROVIDER_ERROR",
        "Translation provider is temporarily unavailable. Please retry."
      ),
      true
    );
  }

  return new ProviderAttemptError(
    new AppError(
      502,
      "PROVIDER_ERROR",
      "Translation provider rejected the request."
    ),
    false
  );
}

function computeBackoffDelayMs(
  attempt: number,
  baseDelayMs: number,
  maxDelayMs: number,
  retryAfterMs: number | undefined,
  randomFn: () => number
): number {
  const exponential = Math.min(maxDelayMs, baseDelayMs * 2 ** attempt);
  const jitter = Math.floor(randomFn() * Math.max(1, Math.floor(exponential * 0.25)));
  const candidate = retryAfterMs !== undefined ? Math.min(maxDelayMs, retryAfterMs) : exponential + jitter;
  return Math.max(10, Math.min(maxDelayMs, candidate));
}

function abortableSleep(ms: number, signal: AbortSignal): Promise<void> {
  return new Promise((resolve, reject) => {
    if (signal.aborted) {
      reject(new DOMException("Aborted", "AbortError"));
      return;
    }
    const timer = setTimeout(() => {
      signal.removeEventListener("abort", onAbort);
      resolve();
    }, ms);
    const onAbort = () => {
      clearTimeout(timer);
      reject(new DOMException("Aborted", "AbortError"));
    };
    signal.addEventListener("abort", onAbort, { once: true });
  });
}

function isAbortError(error: unknown): boolean {
  return (
    typeof error === "object" &&
    error !== null &&
    "name" in error &&
    (error as { name?: unknown }).name === "AbortError"
  );
}
