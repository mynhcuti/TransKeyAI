export type ErrorCode =
  | "INVALID_JSON"
  | "VALIDATION_ERROR"
  | "UNSUPPORTED_LANGUAGE_PAIR"
  | "AUTHENTICATION_REQUIRED"
  | "INVALID_AUTHENTICATION"
  | "NOT_FOUND"
  | "PAYLOAD_TOO_LARGE"
  | "UNSUPPORTED_MEDIA_TYPE"
  | "RATE_LIMIT_EXCEEDED"
  | "TRANSLATION_SERVICE_UNAVAILABLE"
  | "PROVIDER_AUTH_FAILED"
  | "PROVIDER_RATE_LIMITED"
  | "PROVIDER_QUOTA_EXCEEDED"
  | "INVALID_PROVIDER_RESPONSE"
  | "PROVIDER_ERROR"
  | "EMPTY_PROVIDER_RESPONSE"
  | "PROVIDER_TIMEOUT"
  | "INTERNAL_SERVER_ERROR";

export interface ApiErrorResponse {
  success: false;
  request_id: string;
  error: {
    code: ErrorCode;
    message: string;
  };
}

export class AppError extends Error {
  public readonly statusCode: number;
  public readonly code: ErrorCode;
  public readonly retryAfterSeconds?: number;

  constructor(
    statusCode: number,
    code: ErrorCode,
    message: string,
    retryAfterSeconds?: number
  ) {
    super(message);
    this.name = "AppError";
    this.statusCode = statusCode;
    this.code = code;
    this.retryAfterSeconds = retryAfterSeconds;
  }
}

export function buildApiErrorResponse(
  requestId: string,
  code: ErrorCode,
  message: string
): ApiErrorResponse {
  return {
    success: false,
    request_id: requestId,
    error: {
      code,
      message,
    },
  };
}
