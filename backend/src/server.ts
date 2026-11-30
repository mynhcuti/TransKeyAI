import "dotenv/config";
import { buildApp } from "./app.js";
import { loadConfig } from "./config/env.js";
import { createStructuredLogger } from "./utils/logger.js";

async function start(): Promise<void> {
  const config = loadConfig();
  const logger = createStructuredLogger(config.LOG_LEVEL);
  const app = buildApp({ config });

  let shuttingDown = false;

  const shutdown = async (signal: string): Promise<void> => {
    if (shuttingDown) {
      return;
    }
    shuttingDown = true;
    logger.log("info", "server_shutting_down", { signal });
    try {
      await app.close();
      logger.log("info", "server_closed");
      process.exit(0);
    } catch {
      logger.log("error", "server_shutdown_failed", { signal });
      process.exit(1);
    }
  };

  process.on("SIGINT", () => {
    void shutdown("SIGINT");
  });
  process.on("SIGTERM", () => {
    void shutdown("SIGTERM");
  });

  await app.listen({
    host: config.HOST,
    port: config.PORT,
  });

  logger.log("info", "server_started", {
    host: config.HOST,
    port: config.PORT,
    environment: config.NODE_ENV,
    providerMode: config.TRANSLATION_PROVIDER,
    authMode: config.AUTH_MODE,
  });
}

start().catch((error: unknown) => {
  const message = error instanceof Error ? error.message : "Failed to start server";
  process.stderr.write(
    `${JSON.stringify({
      timestamp: new Date().toISOString(),
      level: "fatal",
      event: "server_start_failed",
      message,
    })}\n`
  );
  process.exit(1);
});
