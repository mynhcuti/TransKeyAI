import { createHash, createHmac, createPublicKey, randomBytes, timingSafeEqual, verify } from "node:crypto";
import type { IncomingHttpHeaders } from "node:http";
import type { AppConfig } from "../config/env.js";
import { AppError } from "../utils/errors.js";

const DAY = 86400;
const SKEW = 300;
type Entry = AppConfig["MOBILE_SESSIONS"][number];

function denied(): never {
  throw new AppError(401, "INVALID_AUTHENTICATION", "Invalid or expired device session.");
}

// Access is short-lived. Refresh also requires an Ed25519 signature from the paired device.
// Only the replay cache is transient. Removing an entry revokes both token types on reload.
export class MobileRenewal {
  private readonly entries = new Map<string, Entry>();
  private readonly seen = new Map<string, number>();
  private readonly key: Buffer;

  constructor(secret: string, sessions: Entry[]) {
    this.key = createHmac("sha256", secret).update("TransKeyAI.mobile.v1").digest();
    for (const entry of sessions) {
      if (entry.renewable) {
        const id = createHash("sha256").update(entry.digest).update(String(entry.expiresAt)).digest("base64url");
        this.entries.set(id, entry);
      }
    }
  }

  private mac(payload: string, device: string): string {
    return createHmac("sha256", this.key).update(payload + "\n" + device).digest("base64url");
  }

  private issue(kind: "a1" | "r1", id: string, expires: number, device = ""): string {
    const payload = [kind, id, expires, randomBytes(16).toString("base64url")].join(".");
    return payload + "." + this.mac(payload, device);
  }

  private validate(token: string, kind: "a1" | "r1", device = ""): string | undefined {
    const parts = /^(a1|r1)\.([\w-]{43})\.(\d{10})\.[\w-]{22}\.([\w-]{43})$/.exec(token);
    if (!parts || parts[1] !== kind || !parts[2] || !parts[4] ||
        !this.entries.has(parts[2]) || Number(parts[3]) * 1000 <= Date.now()) return;
    const expected = this.mac(token.slice(0, token.lastIndexOf(".")), device);
    return timingSafeEqual(Buffer.from(expected), Buffer.from(parts[4])) ? parts[2] : undefined;
  }

  allowsAccess(token: string): boolean {
    return this.validate(token, "a1") !== undefined;
  }

  exchange(headers: IncomingHttpHeaders) {
    const token = /^Bearer (\S+)$/i.exec(headers.authorization ?? "")?.[1];
    const device = headers["x-device-key"];
    const stamp = headers["x-device-stamp"];
    const signature = headers["x-device-signature"];
    const now = Math.floor(Date.now() / 1000);
    if (!token || typeof device !== "string" || !/^[A-Za-z0-9+/]{43}=$/.test(device) ||
        typeof stamp !== "string" || !/^\d{10}\.[a-f0-9-]{36}$/i.test(stamp) ||
        Math.abs(Number(stamp.slice(0, 10)) - now) > SKEW ||
        typeof signature !== "string" || !/^[A-Za-z0-9+/]{86}==$/.test(signature)) return denied();

    let id: string | undefined;
    if (/^tk_[\w-]{43}$/.test(token)) {
      const digest = createHash("sha256").update(token).digest();
      for (const [key, entry] of this.entries) {
        if (entry.expiresAt > Date.now() && timingSafeEqual(entry.digest, digest)) id = key;
      }
    } else {
      id = this.validate(token, "r1", device);
    }
    if (!id) return denied();

    const rawKey = Buffer.from(device, "base64");
    if (rawKey.toString("base64") !== device) return denied();
    const replayKey = device + ":" + stamp;
    if (this.seen.has(replayKey)) return denied();
    try {
      const publicKey = createPublicKey({
        format: "jwk", key: { kty: "OKP", crv: "Ed25519", x: rawKey.toString("base64url") },
      });
      const input = Buffer.from("TransKeyAI.refresh.v1\n" + stamp + "\n" + token);
      if (!verify(null, input, publicKey, Buffer.from(signature, "base64"))) return denied();
    } catch {
      return denied();
    }

    for (const [key, until] of this.seen) {
      if (until >= now) break;
      this.seen.delete(key);
    }
    if (this.seen.size >= 10000) {
      throw new AppError(429, "RATE_LIMIT_EXCEEDED", "Retry session renewal later.", 60);
    }
    this.seen.set(replayKey, now + 2 * SKEW);
    return {
      access_token: this.issue("a1", id, now + DAY),
      expires_in: DAY,
      refresh_token: this.issue("r1", id, now + 90 * DAY, device),
      refresh_expires_in: 90 * DAY,
    };
  }
}
