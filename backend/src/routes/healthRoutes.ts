import { Router } from "express";

export function createHealthRouter(providerName: string): Router {
  const router = Router();

  router.get("/health", (_req, res) => {
    res.status(200).json({
      status: "ok",
      service: "transkey-ai-backend",
      provider: providerName,
      timestamp: new Date().toISOString(),
    });
  });

  return router;
}
