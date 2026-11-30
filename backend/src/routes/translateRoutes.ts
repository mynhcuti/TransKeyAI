import { Router } from "express";
import { createTranslateController } from "../controllers/translateController.js";
import type { TranslationService } from "../services/translationService.js";

export function createTranslateRouter(
  translationService: TranslationService,
  maxTextLength: number
): Router {
  const router = Router();
  const handleTranslate = createTranslateController(translationService, maxTextLength);

  router.post("/translate", (req, res, next) => {
    void handleTranslate(req, res, next);
  });

  return router;
}
