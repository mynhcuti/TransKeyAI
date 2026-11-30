import type { FastifyInstance } from "fastify";
import { buildHealthResponse } from "./health.schema.js";

export interface HealthRoutesOptions {
  isAvailable: boolean;
  isMock: boolean;
}

export function registerHealthRoutes(
  app: FastifyInstance,
  options: HealthRoutesOptions
): void {
  const handler = async () => buildHealthResponse(options);

  app.get("/health", handler);
  app.get("/v1/health", handler);
}
