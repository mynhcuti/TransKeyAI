import crypto from "node:crypto";
import type { FastifyInstance } from "fastify";
import type { AppLogger } from "../utils/logger.js";

export interface TransKeyRequestMeta {
  startNs: bigint;
  provider?: string;
  sourceLanguage?: string;
  targetLanguage?: string;
  textLength?: number;
  promptTokens?: number;
  completionTokens?: number;
  totalTokens?: number;
  errorCode?: string;
}

declare module "fastify" {
  interface FastifyRequest {
    transkeyMeta: TransKeyRequestMeta;
  }
}

/**
 * Attaches a request correlation ID (`X-Request-Id`) and logs ONE privacy-safe
 * structured metadata record per completed HTTP request.
 * Never logs request/response bodies, user text, translations, or auth headers.
 */
export function registerRequestContext(
  app: FastifyInstance,
  logger: AppLogger
): void {
  app.decorateRequest("transkeyMeta", undefined as unknown as TransKeyRequestMeta);

  app.addHook("onRequest", async (request, reply) => {
    request.transkeyMeta = {
      startNs: process.hrtime.bigint(),
    };
    reply.header("X-Request-Id", request.id);
  });

  app.addHook("onResponse", async (request, reply) => {
    const meta = request.transkeyMeta;
    const durationMs = meta
      ? Math.round((Number(process.hrtime.bigint() - meta.startNs) / 1_000_000) * 100) / 100
      : 0;
    const statusCode = reply.statusCode;
    const level = statusCode >= 500 ? "error" : statusCode >= 400 ? "warn" : "info";

    const fields: Record<string, unknown> = {
      requestId: request.id,
      method: request.method,
      route: request.routeOptions?.url ?? request.url.split("?")[0],
      statusCode,
      durationMs,
    };

    if (meta?.provider !== undefined) {
      fields.provider = meta.provider;
    }
    if (meta?.sourceLanguage !== undefined) {
      fields.sourceLanguage = meta.sourceLanguage;
    }
    if (meta?.targetLanguage !== undefined) {
      fields.targetLanguage = meta.targetLanguage;
    }
    if (meta?.textLength !== undefined) {
      fields.textLength = meta.textLength;
    }
    if (meta?.promptTokens !== undefined) {
      fields.promptTokens = meta.promptTokens;
    }
    if (meta?.completionTokens !== undefined) {
      fields.completionTokens = meta.completionTokens;
    }
    if (meta?.totalTokens !== undefined) {
      fields.totalTokens = meta.totalTokens;
    }
    if (meta?.errorCode !== undefined) {
      fields.errorCode = meta.errorCode;
    }

    logger.log(level, "http_request_completed", fields);
  });
}

export function generateRequestId(): string {
  return crypto.randomUUID();
}
