import type { FastifyInstance } from "fastify";

export interface SecurityHeadersOptions {
  isProduction: boolean;
}

/**
 * Applies defensive HTTP security headers and strips server metadata.
 * Deliberately omits permissive CORS headers because TransKey AI serves a native iOS client,
 * not arbitrary browser origins.
 */
export function registerSecurityHeaders(
  app: FastifyInstance,
  options: SecurityHeadersOptions
): void {
  app.addHook("onSend", async (_request, reply, payload) => {
    reply.removeHeader("x-powered-by");
    reply.removeHeader("server");

    reply.header("X-Content-Type-Options", "nosniff");
    reply.header("X-Frame-Options", "DENY");
    reply.header("Referrer-Policy", "no-referrer");
    reply.header("Permissions-Policy", "camera=(), microphone=(), geolocation=()");
    reply.header("Content-Security-Policy", "default-src 'none'; frame-ancestors 'none'");
    reply.header("Cache-Control", "no-store");
    reply.header("Pragma", "no-cache");

    if (options.isProduction) {
      reply.header("Strict-Transport-Security", "max-age=31536000; includeSubDomains");
    }

    return payload;
  });
}
