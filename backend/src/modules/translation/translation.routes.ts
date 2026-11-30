import type { FastifyInstance, preHandlerHookHandler } from "fastify";
import { createTranslateController } from "./translation.controller.js";
import type { TranslationService } from "./translation.service.js";

export interface TranslationRoutesOptions {
  translationService: TranslationService;
  maxInputLength: number;
  authHook: preHandlerHookHandler;
  rateLimitHook: preHandlerHookHandler;
}

export function registerTranslationRoutes(
  app: FastifyInstance,
  options: TranslationRoutesOptions
): void {
  const controller = createTranslateController(
    options.translationService,
    options.maxInputLength
  );

  app.post(
    "/v1/translate",
    {
      preHandler: [options.authHook, options.rateLimitHook],
    },
    controller
  );
}
