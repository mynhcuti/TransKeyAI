import type { FastifyError, FastifyInstance } from "fastify";
import { ZodError } from "zod";
import { AppError, buildApiErrorResponse, type ErrorCode } from "../utils/errors.js";

export interface MappedError {
  statusCode: number;
  code: ErrorCode;
  message: string;
  retryAfterSeconds?: number;
}

/**
 * Pure, unit-testable error mapper converting Fastify, Zod, AppError, and unknown exceptions
 * into a consistent public error envelope without leaking internal details or stack traces.
 */
export function mapErrorToPublicResponse(error: unknown): MappedError {
  if (error instanceof AppError) {
    return {
      statusCode: error.statusCode,
      code: error.code,
      message: error.message,
      retryAfterSeconds: error.retryAfterSeconds,
    };
  }

  if (error instanceof ZodError) {
    const firstIssue = error.issues[0];
    const path = firstIssue?.path.join(".") || "body";
    const message = firstIssue ? `${path}: ${firstIssue.message}` : "Invalid request payload.";
    return {
      statusCode: 400,
      code: "VALIDATION_ERROR",
      message,
    };
  }

  if (isFastifyError(error)) {
    if (error.code === "FST_ERR_CTP_BODY_TOO_LARGE" || error.statusCode === 413) {
      return {
        statusCode: 413,
        code: "PAYLOAD_TOO_LARGE",
        message: "Request body exceeds maximum allowed size.",
      };
    }

    if (
      error.code === "FST_ERR_CTP_INVALID_JSON_BODY" ||
      error.code === "FST_ERR_CTP_EMPTY_JSON_BODY" ||
      (error instanceof SyntaxError && error.statusCode === 400)
    ) {
      return {
        statusCode: 400,
        code: "INVALID_JSON",
        message: "Request body must be valid JSON.",
      };
    }

    if (error.code === "FST_ERR_CTP_INVALID_MEDIA_TYPE" || error.statusCode === 415) {
      return {
        statusCode: 415,
        code: "UNSUPPORTED_MEDIA_TYPE",
        message: "Content-Type must be application/json.",
      };
    }
  }

  // Never leak internal exception messages or stack traces to clients.
  return {
    statusCode: 500,
    code: "INTERNAL_SERVER_ERROR",
    message: "An unexpected server error occurred.",
  };
}

export function registerErrorHandlers(app: FastifyInstance): void {
  app.setNotFoundHandler(async (request, reply) => {
    if (request.transkeyMeta) {
      request.transkeyMeta.errorCode = "NOT_FOUND";
    }
    reply.header("X-Request-Id", request.id);
    reply
      .code(404)
      .send(buildApiErrorResponse(request.id, "NOT_FOUND", "Endpoint not found."));
  });

  app.setErrorHandler(async (error, request, reply) => {
    const mapped = mapErrorToPublicResponse(error);

    if (request.transkeyMeta) {
      request.transkeyMeta.errorCode = mapped.code;
    }

    reply.header("X-Request-Id", request.id);
    if (mapped.retryAfterSeconds !== undefined) {
      reply.header("Retry-After", String(mapped.retryAfterSeconds));
    }

    reply
      .code(mapped.statusCode)
      .send(buildApiErrorResponse(request.id, mapped.code, mapped.message));
  });
}

function isFastifyError(error: unknown): error is FastifyError {
  return (
    typeof error === "object" &&
    error !== null &&
    ("code" in error || "statusCode" in error)
  );
}
