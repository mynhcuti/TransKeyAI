import Fastify, { type FastifyInstance } from "fastify";
import { resolveActiveProviderTimeoutMs, type AppConfig } from "./config/env.js";
import { registerErrorHandlers } from "./middleware/error-handler.js";
import { generateRequestId, registerRequestContext } from "./middleware/request-context.js";
import { registerHealthRoutes } from "./modules/health/health.routes.js";
import { registerTranslationRoutes } from "./modules/translation/translation.routes.js";
import { TranslationService } from "./modules/translation/translation.service.js";
import {
  BearerTokenAuthenticator,
  createAuthenticator,
  createAuthPreHandler,
  type RequestAuthenticator,
} from "./plugins/auth.js";
import {
  createRateLimitPreHandler,
  InMemoryFixedWindowRateLimiter,
} from "./plugins/rate-limit.js";
import { registerSecurityHeaders } from "./plugins/security.js";
import type { FetchLike } from "./providers/gemini-translation.provider.js";
import { createTranslationProvider } from "./providers/provider.factory.js";
import type { TranslationProvider } from "./providers/translation-provider.interface.js";
import { createStructuredLogger, type LogWriter } from "./utils/logger.js";

export interface BuildAppOptions {
  config: AppConfig;
  provider?: TranslationProvider;
  fetchFn?: FetchLike;
  authenticator?: RequestAuthenticator;
  logWriter?: LogWriter;
  rateLimiterNow?: () => number;
}

export function buildApp(options: BuildAppOptions): FastifyInstance {
  const { config } = options;
  const providerTimeoutMs = resolveActiveProviderTimeoutMs(config);

  const app = Fastify({
    // Disable Fastify's default raw logger so headers/bodies are never printed;
    // all logging goes through our privacy-safe structured request context logger.
    logger: false,
    bodyLimit: config.MAX_BODY_BYTES,
    trustProxy: config.TRUST_PROXY,
    genReqId: generateRequestId,
    requestTimeout: providerTimeoutMs + 5000,
    connectionTimeout: providerTimeoutMs + 10000,
  });

  const logger = createStructuredLogger(config.LOG_LEVEL, options.logWriter);
  const provider =
    options.provider ?? createTranslationProvider(config, { fetchFn: options.fetchFn });
  const authenticator = options.authenticator ?? createAuthenticator(config);
  const translationService = new TranslationService({
    provider,
    timeoutMs: providerTimeoutMs,
  });
  const rateLimiter = new InMemoryFixedWindowRateLimiter({
    windowMs: config.RATE_LIMIT_WINDOW_MS,
    maxRequests: config.RATE_LIMIT_MAX,
    now: options.rateLimiterNow,
  });

  registerSecurityHeaders(app, { isProduction: config.NODE_ENV === "production" });
  registerRequestContext(app, logger);
  registerErrorHandlers(app);

  registerHealthRoutes(app, {
    isAvailable: translationService.isAvailable,
    isMock: translationService.isMock,
  });

  const rateLimitHook = createRateLimitPreHandler(rateLimiter, config.TRUST_PROXY);
  if (authenticator instanceof BearerTokenAuthenticator) {
    app.post("/v1/session/refresh", { preHandler: rateLimitHook }, async request =>
      authenticator.renewal.exchange(request.headers)
    );
  }

  registerTranslationRoutes(app, {
    translationService,
    maxInputLength: config.TRANSLATION_MAX_INPUT_LENGTH,
    authHook: createAuthPreHandler(authenticator),
    rateLimitHook,
  });

  return app;
}
