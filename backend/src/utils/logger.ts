export type LogLevel = "fatal" | "error" | "warn" | "info" | "debug" | "silent";

const LOG_LEVEL_WEIGHT: Record<LogLevel, number> = {
  debug: 10,
  info: 20,
  warn: 30,
  error: 40,
  fatal: 50,
  silent: 100,
};

const SENSITIVE_KEY_PATTERN =
  /^(text|source_?text|translated_?text|body|payload|prompt|messages|contents|system_?instruction|authorization|cookie|set-cookie|x-api-key|x-goog-api-key|api_?key|secret|token|password|credential|backend_api_secret|gemini_api_key|openai_compatible_api_key|ollama_api_key)$/i;

export const REDACTED_VALUE = "[REDACTED]";

/**
 * Recursively strips/redacts any sensitive keys (user text, translations, auth headers, secrets)
 * from structured log objects as defense-in-depth.
 */
export function redactLogValue(value: unknown, depth = 0): unknown {
  if (depth > 8 || value === null || value === undefined) {
    return value;
  }
  if (Array.isArray(value)) {
    return value.map((item) => redactLogValue(item, depth + 1));
  }
  if (typeof value === "object") {
    const input = value as Record<string, unknown>;
    const sanitized: Record<string, unknown> = {};
    for (const [key, entryValue] of Object.entries(input)) {
      if (SENSITIVE_KEY_PATTERN.test(key)) {
        sanitized[key] = REDACTED_VALUE;
      } else {
        sanitized[key] = redactLogValue(entryValue, depth + 1);
      }
    }
    return sanitized;
  }
  return value;
}

export interface StructuredLogRecord {
  timestamp: string;
  level: Exclude<LogLevel, "silent">;
  event: string;
  requestId?: string;
  method?: string;
  route?: string;
  statusCode?: number;
  durationMs?: number;
  provider?: string;
  sourceLanguage?: string;
  targetLanguage?: string;
  textLength?: number;
  errorCode?: string;
  [key: string]: unknown;
}

export type LogWriter = (record: StructuredLogRecord) => void;

export interface AppLogger {
  log(level: Exclude<LogLevel, "silent">, event: string, fields?: Record<string, unknown>): void;
}

export const stdoutLogWriter: LogWriter = (record) => {
  process.stdout.write(`${JSON.stringify(record)}\n`);
};

export function createStructuredLogger(
  minLevel: LogLevel = "info",
  writer: LogWriter = stdoutLogWriter
): AppLogger {
  return {
    log(level, event, fields = {}) {
      if (LOG_LEVEL_WEIGHT[level] < LOG_LEVEL_WEIGHT[minLevel]) {
        return;
      }
      const redactedFields = redactLogValue(fields) as Record<string, unknown>;
      const record: StructuredLogRecord = {
        ...redactedFields,
        timestamp: new Date().toISOString(),
        level,
        event,
      };
      writer(record);
    },
  };
}
