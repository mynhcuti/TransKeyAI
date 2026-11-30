import "dotenv/config";
import { createApp } from "./app.js";
import { loadConfig } from "./config/env.js";

const config = loadConfig();
const app = createApp({ config });

const server = app.listen(config.PORT, config.HOST, () => {
  process.stdout.write(
    `${JSON.stringify({
      timestamp: new Date().toISOString(),
      level: "info",
      event: "server_started",
      host: config.HOST,
      port: config.PORT,
      provider: config.TRANSLATION_PROVIDER,
      environment: config.NODE_ENV,
    })}\n`
  );
});

function shutdown(signal: string) {
  process.stdout.write(
    `${JSON.stringify({
      timestamp: new Date().toISOString(),
      level: "info",
      event: "server_shutting_down",
      signal,
    })}\n`
  );
  server.close(() => {
    process.exit(0);
  });
}

process.on("SIGINT", () => shutdown("SIGINT"));
process.on("SIGTERM", () => shutdown("SIGTERM"));
