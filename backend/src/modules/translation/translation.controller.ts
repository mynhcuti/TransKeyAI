import type { FastifyReply, FastifyRequest } from "fastify";
import { validateTranslateRequest } from "./translation.schema.js";
import type { TranslationService } from "./translation.service.js";

export function createTranslateController(
  translationService: TranslationService,
  maxInputLength: number
) {
  return async function handleTranslate(
    request: FastifyRequest,
    reply: FastifyReply
  ): Promise<void> {
    const payload = validateTranslateRequest(request.body, maxInputLength);

    // Record ONLY privacy-safe operational metadata for structured logging (never text content).
    request.transkeyMeta.provider = translationService.providerName;
    request.transkeyMeta.sourceLanguage = payload.source_language;
    request.transkeyMeta.targetLanguage = payload.target_language;
    request.transkeyMeta.textLength = payload.text.length;

    const response = await translationService.translate(payload, request.id);
    reply.code(200).send(response);
  };
}
