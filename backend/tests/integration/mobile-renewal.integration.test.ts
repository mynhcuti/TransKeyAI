import { createHash, generateKeyPairSync, randomBytes, randomUUID, sign } from "node:crypto";
import { afterEach, describe, expect, it, vi } from "vitest";
import { buildApp } from "../../src/app.js";
import { loadConfig } from "../../src/config/env.js";

const day = 86400_000;
const start = Date.now();
const code = "tk_" + randomBytes(32).toString("base64url");
const secret = randomBytes(32).toString("hex");
const entry = createHash("sha256").update(code).digest("hex") + ":" + Math.floor((start + day) / 1000);
const device = generateKeyPairSync("ed25519");
const logs: string[] = [];
const apps: ReturnType<typeof buildApp>[] = [];

function makeApp(sessions = entry + ":renew", limit = 60) {
  const config = loadConfig({
    NODE_ENV: "test", AUTH_MODE: "bearer", BACKEND_API_SECRET: secret,
    MOBILE_SESSIONS: sessions, TRANSLATION_PROVIDER: "mock", RATE_LIMIT_MAX: String(limit),
  });
  const app = buildApp({ config, logWriter: record => logs.push(JSON.stringify(record)) });
  apps.push(app);
  return app;
}

function proof(token: string, keys = device) {
  const stamp = Math.floor(Date.now() / 1000) + "." + randomUUID();
  const message = Buffer.from("TransKeyAI.refresh.v1\n" + stamp + "\n" + token);
  const pub = keys.publicKey.export({ format: "jwk" }).x ?? "";
  return {
    authorization: "Bearer " + token,
    "x-device-key": Buffer.from(pub, "base64url").toString("base64"),
    "x-device-stamp": stamp,
    "x-device-signature": sign(null, message, keys.privateKey).toString("base64"),
  };
}

const renew = (app: ReturnType<typeof makeApp>, headers: ReturnType<typeof proof>) =>
  app.inject({ method: "POST", url: "/v1/session/refresh", headers });
const translate = (app: ReturnType<typeof makeApp>, token: string) =>
  app.inject({ method: "POST", url: "/v1/translate", headers: { authorization: "Bearer " + token },
    payload: { text: "Xin chào" } });

afterEach(async () => {
  vi.useRealTimers();
  await Promise.all(apps.splice(0).map(app => app.close()));
  logs.length = 0;
});

describe("device renewal", () => {
  it("survives a restart and multiple 24h boundaries, then expires after inactivity", async () => {
    vi.useFakeTimers({ toFake: ["Date"] });
    vi.setSystemTime(start);
    const app = makeApp();
    const first = await renew(app, proof(code));
    expect(first.statusCode).toBe(200);
    expect(first.headers["cache-control"]).toBe("no-store");
    const pair = first.json();
    expect(pair.expires_in).toBe(86400);
    expect((await translate(app, pair.access_token)).statusCode).toBe(200);
    vi.setSystemTime(start + day);
    const restarted = makeApp();
    expect((await translate(restarted, pair.access_token)).statusCode).toBe(401);
    expect((await renew(restarted, proof(code))).statusCode).toBe(401);
    const next = await renew(restarted, proof(pair.refresh_token));
    expect(next.statusCode).toBe(200);
    expect(next.json().refresh_token).not.toBe(pair.refresh_token);
    expect((await translate(restarted, next.json().access_token)).statusCode).toBe(200);
    vi.setSystemTime(start + 90 * day);
    expect((await renew(restarted, proof(pair.refresh_token))).statusCode).toBe(401);
    expect((await renew(restarted, proof(next.json().refresh_token))).statusCode).toBe(200);
    vi.setSystemTime(start + 92 * day);
    expect((await renew(restarted, proof(next.json().refresh_token))).statusCode).toBe(401);
    for (const value of [code, pair.access_token, pair.refresh_token, secret]) {
      expect(logs.join("")).not.toContain(value);
    }
  });

  it("checks key possession, proof freshness, replay, credential purpose and revocation", async () => {
    const app = makeApp();
    const signed = proof(code);
    const pair = (await renew(app, signed)).json();
    expect((await renew(app, signed)).statusCode).toBe(401);
    expect((await renew(app, proof(secret))).statusCode).toBe(401);
    expect((await renew(app, proof(pair.access_token))).statusCode).toBe(401);
    expect((await translate(app, pair.refresh_token)).statusCode).toBe(401);
    expect((await translate(app, pair.access_token + "x")).statusCode).toBe(401);
    expect((await renew(app, proof(pair.refresh_token, generateKeyPairSync("ed25519")))).statusCode).toBe(401);
    const bad = proof(pair.refresh_token);
    bad["x-device-signature"] = randomBytes(64).toString("base64");
    expect((await renew(app, bad)).statusCode).toBe(401);
    const revoked = makeApp("");
    expect((await renew(revoked, proof(pair.refresh_token))).statusCode).toBe(401);
    expect((await translate(revoked, pair.access_token)).statusCode).toBe(401);
    const stale = proof(pair.refresh_token);
    vi.useFakeTimers({ toFake: ["Date"] });
    vi.setSystemTime(Date.now() + 600_000);
    expect((await renew(app, stale)).statusCode).toBe(401);
  });

  it("allows personal pairing after prolonged inactivity until revoked", async () => {
    vi.useFakeTimers({ toFake: ["Date"] });
    vi.setSystemTime(start + 3650 * day);
    const permanent = entry.split(":")[0] + ":never:renew";
    expect((await renew(makeApp(permanent), proof(code))).statusCode).toBe(200);
    expect((await renew(makeApp(""), proof(code))).statusCode).toBe(401);
  });

  it("keeps legacy codes temporary and limits attempts before checking proof", async () => {
    const app = makeApp(entry, 1);
    expect((await renew(app, proof(code))).statusCode).toBe(401);
    expect((await renew(app, proof(code))).statusCode).toBe(429);
    expect((await translate(makeApp(entry), code)).statusCode).toBe(200);
  });
});
