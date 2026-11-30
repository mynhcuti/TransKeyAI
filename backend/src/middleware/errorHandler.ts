import type { NextFunction, Request, Response } from "express";
import { ZodError } from "zod";
import { AppError, type ApiErrorResponse } from "../types/translation.js";

export function errorHandler(
  err: unknown,
  _req: Request,
  res: Response,
  _next: NextFunction
): void {
  // Handle malformed JSON bodies from express.json()
  if (
    err instanceof SyntaxError &&
    "status" in err &&
    (err as { status?: unknown }).status === 400
  ) {
    res.locals.errorCode = "INVALID_JSON";
    const body: ApiErrorResponse = {
      success: false,
      error: {
        code: "INVALID_JSON",
        message: "Request body must be valid JSON.",
      },
    };
    res.status(400).json(body);
    return;
  }

  if (err instanceof ZodError) {
    res.locals.errorCode = "VALIDATION_ERROR";
    const firstIssue = err.issues[0];
    const message = firstIssue
      ? `${firstIssue.path.join(".") || "body"}: ${firstIssue.message}`
      : "Invalid request payload.";
    const body: ApiErrorResponse = {
      success: false,
      error: {
        code: "VALIDATION_ERROR",
        message,
      },
    };
    res.status(400).json(body);
    return;
  }

  if (err instanceof AppError) {
    res.locals.errorCode = err.code;
    if (err.retryAfterSeconds !== undefined) {
      res.setHeader("Retry-After", String(err.retryAfterSeconds));
    }
    const body: ApiErrorResponse = {
      success: false,
      error: {
        code: err.code,
        message: err.message,
      },
    };
    res.status(err.statusCode).json(body);
    return;
  }

  res.locals.errorCode = "INTERNAL_SERVER_ERROR";
  const body: ApiErrorResponse = {
    success: false,
    error: {
      code: "INTERNAL_SERVER_ERROR",
      message: "An unexpected server error occurred.",
    },
  };
  res.status(500).json(body);
}
