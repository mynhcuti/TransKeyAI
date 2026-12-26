import { randomBytes, createHash } from "node:crypto";

if (!process.stdout.isTTY || process.env.CI) {
  throw new Error("Run interactively on a trusted workstation only.");
}
const token = "tk_" + randomBytes(32).toString("base64url");
const digest = createHash("sha256").update(token).digest("hex");
const expires = Math.floor(Date.now() / 1000) + 86400;
console.log("Append to MOBILE_SESSIONS (comma-separated):", digest + ":" + expires + (process.argv.includes("--renew") ? ":renew" : ""));
console.log("Pair before:", new Date(expires * 1000).toISOString());
console.log("Private iOS session code (shown once):", token);
