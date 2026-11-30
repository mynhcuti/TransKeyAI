import express, { type Express } from "express";
import helmet from "helmet";
import type { AppConfig } from "./config/env.js";
import { errorHandler } from "./middleware/errorHandler.js";
import { createRateLimiter } from "./middleware/rateLimiter.js";
import { createRequestLogger, type LogWriter } from "./middleware/requestLogger.js";
import { createTranslationProvider } from "./providers/providerFactory.js";
import type { TranslationProvider } from "./providers/TranslationProvider.js";
import { createHealthRouter } from "./routes/healthRoutes.js";
import { createTranslateRouter } from "./routes/translateRoutes.js";
import { TranslationService } from "./services/translationService.js";
import { AppError } from "./types/translation.js";

export interface CreateAppOptions {
  config: AppConfig;
  provider?: TranslationProvider;
  logWriter?: LogWriter;
  rateLimiterNow?: () => number;
}

export function createApp(options: CreateAppOptions): Express {
  const app = express();
  app.disable("x-powered-by");

  const provider = options.provider ?? createTranslationProvider(options.config);
  const translationService = new TranslationService({
    provider,
    timeoutMs: options.config.PROVIDER_TIMEOUT_MS,
  });

  app.use(helmet());
  app.use(express.json({ limit: "32kb" }));
  app.use(createRequestLogger(options.logWriter));

  app.use(createHealthRouter(provider.name));

  const rateLimiter = createRateLimiter({
    windowMs: options.config.RATE_LIMIT_WINDOW_MS,
    maxRequests: options.config.RATE_LIMIT_MAX_REQUESTS,
    now: options.rateLimiterNow,
  });

  app.use(
    "/v1",
    rateLimiter,
    createTranslateRouter(translationService, options.config.MAX_TEXT_LENGTH)
  );

  // 404 fallback
  app.use((_req, _res, next) => {
    next(new AppError(404, "NOT_FOUND", "Endpoint not found."));
  });

  app.use(errorHandler);

  return app;
}
