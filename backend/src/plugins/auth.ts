import { MobileRenewal } from "./mobile-renewal.js";
import crypto from "node:crypto";
import type { IncomingHttpHeaders } from "node:http";
import type { preHandlerHookHandler } from "fastify";
import type { AppConfig } from "../config/env.js";
import { AppError } from "../utils/errors.js";

export type AuthOutcome =
  | { authenticated: true; mode: "disabled" | "public" | "bearer" }
  | { authenticated: false; code: "AUTHENTICATION_REQUIRED" | "INVALID_AUTHENTICATION"; message: string };

/**
 * Swappable authentication boundary so Milestone 4's explicit server-side bearer check
 * can later be replaced by Apple App Attest, short-lived signed session tokens, or user auth
 * without modifying translation route handlers.
 */
export interface RequestAuthenticator {
  readonly mode: string;
  authenticate(headers: IncomingHttpHeaders): AuthOutcome;
}

export class DisabledAuthenticator implements RequestAuthenticator {
  public readonly mode = "disabled";

  public authenticate(_headers: IncomingHttpHeaders): AuthOutcome {
    return { authenticated: true, mode: "disabled" };
  }
}

/**
 * Explicit opt-in keyless mode for direct mobile clients without pairing codes.
 * Protected by per-IP rate limiting, strict payload size/length bounds, and server-side API keys.
 */
export class PublicAuthenticator implements RequestAuthenticator {
  public readonly mode = "public";

  public authenticate(_headers: IncomingHttpHeaders): AuthOutcome {
    return { authenticated: true, mode: "public" };
  }
}

/**
 * Server-side Bearer token verifier using constant-time SHA-256 comparison.
 *
 * SECURITY LIMITATION:
 * A static secret embedded inside a public iOS app or keyboard extension binary is NOT
 * confidential and can be extracted by reverse engineering. Use `bearer` mode strictly for
 * server-to-server gateways, staging tests, or private deployments; public mobile production
 * deployments should adopt Apple App Attest / short-lived session tokens or user accounts.
 */
export class BearerTokenAuthenticator implements RequestAuthenticator {
  public readonly mode = "bearer";
  readonly renewal: MobileRenewal;
  private readonly expectedDigest: Buffer;

  constructor(secret: string, private readonly sessions: AppConfig["MOBILE_SESSIONS"] = []) {
    this.expectedDigest = sha256(secret);
    this.renewal = new MobileRenewal(secret, sessions);
  }

  public authenticate(headers: IncomingHttpHeaders): AuthOutcome {
    const rawHeader = headers.authorization;
    const headerValue = Array.isArray(rawHeader) ? rawHeader[0] : rawHeader;

    if (!headerValue || !headerValue.trim()) {
      return {
        authenticated: false,
        code: "AUTHENTICATION_REQUIRED",
        message: "Missing Authorization header.",
      };
    }

    const match = /^Bearer\s+(\S+)$/i.exec(headerValue.trim());
    if (!match?.[1]) {
      return {
        authenticated: false,
        code: "INVALID_AUTHENTICATION",
        message: "Authorization header must use Bearer token format.",
      };
    }

    const candidateDigest = sha256(match[1]);
    const mobile = /^tk_[A-Za-z0-9_-]{43}$/.test(match[1]) && this.sessions.some(
      session => session.expiresAt > Date.now() && crypto.timingSafeEqual(session.digest, candidateDigest)
    );
    if (!mobile && !this.renewal.allowsAccess(match[1]) && !crypto.timingSafeEqual(this.expectedDigest, candidateDigest)) {
      return {
        authenticated: false,
        code: "INVALID_AUTHENTICATION",
        message: "Invalid authentication credentials.",
      };
    }

    return { authenticated: true, mode: "bearer" };
  }
}

export function createAuthenticator(config: AppConfig): RequestAuthenticator {
  switch (config.AUTH_MODE) {
    case "disabled":
      return new DisabledAuthenticator();
    case "public":
      return new PublicAuthenticator();
    case "bearer":
      return new BearerTokenAuthenticator(config.BACKEND_API_SECRET, config.MOBILE_SESSIONS);
  }
}

export function createAuthPreHandler(authenticator: RequestAuthenticator): preHandlerHookHandler {
  return async function authPreHandler(request) {
    const outcome = authenticator.authenticate(request.headers);
    if (!outcome.authenticated) {
      throw new AppError(401, outcome.code, outcome.message);
    }
  };
}

function sha256(input: string): Buffer {
  return crypto.createHash("sha256").update(input, "utf8").digest();
}
