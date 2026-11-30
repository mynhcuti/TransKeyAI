import type { NextFunction, Request, Response } from "express";
import type { TranslationService } from "../services/translationService.js";
import { createTranslateRequestSchema } from "../types/translation.js";

export function createTranslateController(
  translationService: TranslationService,
  maxTextLength: number
) {
  const requestSchema = createTranslateRequestSchema(maxTextLength);

  return async function handleTranslate(
    req: Request,
    res: Response,
    next: NextFunction
  ): Promise<void> {
    try {
      const payload = requestSchema.parse(req.body);

      // Record non-sensitive metadata for structured logging (never text content)
      res.locals.provider = translationService.providerName;
      res.locals.sourceLanguage = payload.source_language;
      res.locals.targetLanguage = payload.target_language;
      res.locals.textLength = payload.text.length;

      const result = await translationService.translate(payload);
      res.status(200).json(result);
    } catch (error) {
      next(error);
    }
  };
}
