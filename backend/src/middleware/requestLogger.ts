import crypto from "node:crypto";
import type { NextFunction, Request, Response } from "express";

export interface StructuredLogRecord {
  timestamp: string;
  level: "info" | "warn" | "error";
  requestId: string;
  method: string;
  path: string;
  statusCode: number;
  durationMs: number;
  provider?: string;
  sourceLanguage?: string;
  targetLanguage?: string;
  textLength?: number;
  errorCode?: string;
}

export type LogWriter = (record: StructuredLogRecord) => void;

export const defaultLogWriter: LogWriter = (record) => {
  process.stdout.write(`${JSON.stringify(record)}\n`);
};

/**
 * Privacy-first structured request logger.
 * Explicitly logs ONLY request metadata (lengths, language codes, status, duration).
 * Never logs request text, translated text, or authorization headers.
 */
export function createRequestLogger(writer: LogWriter = defaultLogWriter) {
  return function requestLogger(req: Request, res: Response, next: NextFunction): void {
    const requestId = crypto.randomUUID();
    const startNs = process.hrtime.bigint();

    res.locals.requestId = requestId;
    res.setHeader("X-Request-Id", requestId);

    res.on("finish", () => {
      const durationMs = Number(process.hrtime.bigint() - startNs) / 1_000_000;
      const statusCode = res.statusCode;

      const level: StructuredLogRecord["level"] =
        statusCode >= 500 ? "error" : statusCode >= 400 ? "warn" : "info";

      const record: StructuredLogRecord = {
        timestamp: new Date().toISOString(),
        level,
        requestId,
        method: req.method,
        path: req.path,
        statusCode,
        durationMs: Math.round(durationMs * 100) / 100,
      };

      if (typeof res.locals.provider === "string") {
        record.provider = res.locals.provider;
      }
      if (typeof res.locals.sourceLanguage === "string") {
        record.sourceLanguage = res.locals.sourceLanguage;
      }
      if (typeof res.locals.targetLanguage === "string") {
        record.targetLanguage = res.locals.targetLanguage;
      }
      if (typeof res.locals.textLength === "number") {
        record.textLength = res.locals.textLength;
      }
      if (typeof res.locals.errorCode === "string") {
        record.errorCode = res.locals.errorCode;
      }

      writer(record);
    });

    next();
  };
}
