#!/usr/bin/env node
/**
 * Controlled latency benchmark for TransKey AI backend (`POST /v1/translate`).
 * Sends short fictional Arena of Valor Taiwan (vi -> zh-TW, gaming) messages and
 * reports ONLY aggregate timing/error statistics (never prints text or credentials).
 *
 * Usage (PowerShell):
 *   $env:TRANSKEY_BENCH_URL = "https://your-staging-host.onrender.com"
 *   $env:TRANSKEY_BENCH_BEARER = "<optional-staging-bearer-token>"
 *   npm run bench:latency
 */
const baseUrl = (process.env.TRANSKEY_BENCH_URL || "http://127.0.0.1:3000").replace(/\/+$/, "");
const smoke = process.argv.includes("--smoke");
if (smoke && (!process.env.TRANSKEY_BENCH_URL || new URL(baseUrl).protocol !== "https:")) {
  throw new Error("Set TRANSKEY_BENCH_URL to the HTTPS staging endpoint.");
}

const bearer = (process.env.TRANSKEY_BENCH_BEARER || "").trim();
const timeoutMs = Number(process.env.TRANSKEY_BENCH_TIMEOUT_MS || "20000");

const SAMPLE_MESSAGES = [
  "Tập trung ăn rồng đi!",
  "Đừng đi lẻ, chờ hỗ trợ.",
  "Rút lui thôi, chưa có chiêu cuối.",
  "Đẩy xong đường dưới rồi lên giao tranh tổng.",
  "Cảm ơn nhiều nha, đánh hay lắm!",
];

async function runOne(text) {
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), timeoutMs);
  const start = performance.now();

  try {
    const headers = {
      "Content-Type": "application/json",
      Accept: "application/json",
    };
    if (bearer) {
      headers.Authorization = `Bearer ${bearer}`;
    }

    const res = await fetch(`${baseUrl}/v1/translate`, {
      method: "POST",
      redirect: "error",
      headers,
      body: JSON.stringify({
        text,
        source_language: "vi",
        target_language: "zh-TW",
        tone: "gaming",
      }),
      signal: controller.signal,
    });

    const elapsedMs = Math.round(performance.now() - start);
    let provider = "unknown";
    let isMock = null;
    let errorCode = null;
    let hasTranslation = false;

    try {
      const json = await res.json();
      if (json && typeof json === "object") {
        hasTranslation = typeof json.translated_text === "string" && json.translated_text.trim().length > 0;
        if (typeof json.provider === "string") provider = json.provider;
        if (typeof json.is_mock === "boolean") isMock = json.is_mock;
        if (json.error && typeof json.error.code === "string") errorCode = json.error.code;
      }
    } catch {
      errorCode = "INVALID_JSON_RESPONSE";
    }

    const validLiveResult = hasTranslation && isMock === false;
    if (smoke && res.ok && !validLiveResult) {
      errorCode = "EXPECTED_LIVE_TRANSLATION";
    }
    return {
      ok: res.ok && (!smoke || validLiveResult),
      status: res.status,
      timedOut: res.status === 504,
      elapsedMs,
      provider,
      isMock,
      errorCode,
    };
  } catch (err) {
    const elapsedMs = Math.round(performance.now() - start);
    const timedOut = err && typeof err === "object" && err.name === "AbortError";
    return {
      ok: false,
      status: 0,
      timedOut,
      elapsedMs,
      provider: "unknown",
      isMock: null,
      errorCode: timedOut ? "CLIENT_TIMEOUT" : "NETWORK_ERROR",
    };
  } finally {
    clearTimeout(timer);
  }
}

function percentile(sorted, p) {
  if (sorted.length === 0) return 0;
  const idx = Math.min(sorted.length - 1, Math.ceil((p / 100) * sorted.length) - 1);
  return sorted[idx];
}

const results = [];
for (const msg of smoke ? SAMPLE_MESSAGES.slice(0, 1) : SAMPLE_MESSAGES) {
  results.push(await runOne(msg));
}

const durations = results.map((r) => r.elapsedMs).sort((a, b) => a - b);
const successCount = results.filter((r) => r.ok).length;
const timeoutCount = results.filter((r) => r.timedOut).length;
const errorCount = results.length - successCount;

const summary = {
  targetHost: new URL(baseUrl).host,
  totalRequests: results.length,
  successCount,
  errorCount,
  errorRatePercent: Math.round((errorCount / results.length) * 100),
  timeoutCount,
  timeoutRatePercent: Math.round((timeoutCount / results.length) * 100),
  provider: results.find((r) => r.provider !== "unknown")?.provider ?? "unknown",
  isMock: results.find((r) => r.isMock !== null)?.isMock ?? null,
  latencyMs: {
    min: durations[0] ?? 0,
    p50: percentile(durations, 50),
    p95: percentile(durations, 95),
    max: durations[durations.length - 1] ?? 0,
  },
  perRequestStatus: results.map((r, i) => ({
    index: i + 1,
    status: r.status,
    elapsedMs: r.elapsedMs,
    errorCode: r.errorCode,
  })),
};

process.stdout.write(`${JSON.stringify(summary, null, 2)}\n`);
process.exit(errorCount > 0 ? 1 : 0);
