# Milestone 7 — HTTPS Staging Deployment, Signed iOS Build & Windows-Friendly Device Guide

This guide covers everything required to deploy the TransKey AI HTTPS staging backend, build a properly signed `.ipa` from Windows via GitHub Actions, install it on a physical iPhone, measure latency, and run the **Arena of Valor Taiwan (傳說對決)** verification plan.

---

## 1. Staging Backend Hosting Comparison (3 Options)

| Option | Runtime & HTTPS | Free / Low-Cost Dev Tier | Limitations & Trade-Offs |
| --- | --- | --- | --- |
| **Render (Web Service via Docker)** *(Recommended for initial staging)* | Native `backend/Dockerfile`, automatic TLS/HTTPS (`*.onrender.com`), `/health` check, encrypted env vars | Free tier available without credit card | Spins down after 15 min idle (30–50s cold start), 750 free instance hours/month, limited RAM/CPU; free tier is **not** permanent or suitable for live gaming production |
| **Fly.io (Docker)** *(Recommended for low-latency Asia staging/prod)* | Native `backend/Dockerfile`, auto-HTTPS, edge regions near Vietnam & Taiwan (`sin` Singapore / `hkg` Hong Kong) | Low-cost pay-as-you-go shared CPU (~$2–$5/mo) | Requires payment card on file; billed by usage; fast wake (~1–3s) vs Render free sleep |
| **Railway (Docker)** | Native `backend/Dockerfile`, auto-HTTPS, clean env secrets UI | Trial credit then $5/mo Hobby plan | No permanent free tier; simple always-on staging without forced sleep |

**Current private beta** — See [session provisioning](API_DOCUMENTATION.md#private-mobile-sessions) and the current Render blueprint (OpenAI-compatible Groq). The following notes describe the historical Milestone 7 configuration.

**Chosen Staging Option**: **Render (`render.yaml` included in repo root)** for zero-cost initial HTTPS staging using `backend/Dockerfile` in `singapore` region with `NODE_ENV=production`, `TRUST_PROXY=true`, `AUTH_MODE=bearer`, and `TRANSLATION_PROVIDER=gemini` (`gemini-2.5-flash-lite` for fast chat latency). Move to **Fly.io (`sin`/`hkg`)** or a paid always-on instance before evaluating real-time match latency so cold starts do not skew results.

> **Important**: You remain responsible for upstream AI API usage costs (Gemini / OpenAI-compatible). Never commit `.env` or API keys to Git.

### Deploying to Render (Manual Steps — Requires Your Account)
1. Sign in to [render.com](https://render.com) → **New → Blueprint** → connect your `TransKeyAI` GitHub repository (it reads [render.yaml](../render.yaml)).
2. In Render Dashboard → **Environment**, manually enter the two `sync: false` secrets:
   - `GEMINI_API_KEY` (your Google AI Studio key)
   - `BACKEND_API_SECRET` (a random 32+ character string, e.g., generated locally via PowerShell: `[Convert]::ToBase64String((1..32 | ForEach-Object { Get-Random -Maximum 256 }))`)
3. Deploy and verify liveness:
   ```powershell
   Invoke-RestMethod "https://<your-service>.onrender.com/health"
   ```
   Confirm `status: "ok"`, `translation_available: true`, `provider_mode: "configured"`.

---

## 2. Authentication Boundary Assessment (Staging vs Public Production)

- **Why no static bearer token in iOS**: Any static secret compiled into an iOS `.ipa` or stored in App Group `UserDefaults` can be extracted from the binary. Therefore, `TransKeyAI` **never** embeds `BACKEND_API_SECRET` or AI provider keys.
- **Controlled Staging Boundary**:
  - Staging defaults to `AUTH_MODE=bearer` (`NODE_ENV=production` fails closed if `AUTH_MODE=disabled`).
  - Use a private staging gateway (e.g., Cloudflare Access / WireGuard / private reverse proxy) or test controlled curl/PowerShell requests with `Authorization: Bearer` during backend verification. Do **not** disable authentication on a publicly exposed URL without accepting abuse/quota risk and tightening `RATE_LIMIT_MAX`.
- **Public Production Authentication Plan (Milestone 8)**:
  - Implement **Apple App Attest** (`DCAppAttestService` in iOS) exchanging a hardware-backed attestation/assertion at `POST /v1/auth/attest` for a **short-lived signed session token** (e.g., 15-minute JWT), backed by **Redis** distributed rate limiting and challenge storage.

---

## 3. Apple Code Signing Options (Windows Developer, No Local Mac)

| Signing Method | Apple Account Required | Device Registration | Expiration & Limits | Best For |
| --- | --- | --- | --- | --- |
| **Development** | Apple Developer Program (\$99/yr) | Register iPhone UDID in Developer Portal (up to 100 devices) | 1 year; signed with `Apple Development` cert | Direct personal iPhone testing with Xcode/Apple Configurator/sideload tools |
| **Ad Hoc** | Apple Developer Program (\$99/yr) | Register iPhone UDID in both App & Keyboard profiles | 1 year; signed with `Apple Distribution` cert | Sharing signed `.ipa` with a small tester group |
| **TestFlight (`app-store`)** | Apple Developer Program (\$99/yr) + App Store Connect app record | No UDID needed; invite via Apple ID email | 90 days per build; easiest over-the-air install on Windows! | **Easiest physical iPhone install from Windows** once Apple Developer membership is active |

> **Important**: An **unsigned `.ipa`** (from `ios-build.yml` `package_unsigned_ipa=true`) **cannot** be installed directly on a non-jailbroken iPhone without external re-signing of **both** `TransKey AI.app` and `PlugIns/TransKeyKeyboard.appex` with matching App Group entitlements.

---

## 4. Building a Signed IPA via GitHub Actions (`.github/workflows/ios-signed-build.yml`)

The manual-only workflow [.github/workflows/ios-signed-build.yml](../.github/workflows/ios-signed-build.yml) never runs on pull requests, verifies strict code signatures + App Group entitlements on **both** `TransKey AI.app` and `TransKeyKeyboard.appex`, injects `TRANSKEY_STAGING_BACKEND_URL` + `TRANSKEY_DEFAULT_ENVIRONMENT=staging` into both `Info.plist` files, and always deletes temporary keychains/profiles.

### Required GitHub Repository Secrets (**Settings → Secrets and variables → Actions**)
Never paste private keys or passwords into chat or commit them to Git. Encode `.p12` / `.mobileprovision` locally in PowerShell (`[Convert]::ToBase64String([IO.File]::ReadAllBytes("path"))`):

| Secret Name | Purpose |
| --- | --- |
| `APPLE_CERT_P12_BASE64` | Base64-encoded Apple Development or Distribution `.p12` certificate |
| `APPLE_CERT_PASSWORD` | Password protecting the `.p12` file |
| `APPLE_APP_PROFILE_BASE64` | Base64-encoded `.mobileprovision` for `<app_bundle_id>` with App Group enabled |
| `APPLE_KEYBOARD_PROFILE_BASE64` | Base64-encoded `.mobileprovision` for `<app_bundle_id>.keyboard` with the **exact same** App Group enabled |
| `APPLE_TEAM_ID` | 10-character Apple Developer Team ID |
| `ASC_API_KEY_ID` *(TestFlight only)* | App Store Connect API Key ID |
| `ASC_API_ISSUER_ID` *(TestFlight only)* | App Store Connect API Issuer UUID |
| `ASC_API_PRIVATE_KEY_BASE64` *(TestFlight only)* | Base64-encoded `AuthKey_<ID>.p8` private key |

### Running the Signed Build
1. Open **GitHub → Actions → iOS Signed Device Build & IPA → Run workflow**.
2. Choose `distribution_method` (`development`, `ad-hoc`, or `app-store`), enter your `app_bundle_id`, `app_group_id`, and `staging_backend_url` (`https://...`).
3. Download the verified artifact (`TransKeyAI-signed-<method>-ipa`) — or install directly via the **TestFlight** app if `upload_to_testflight = true`.

---

## 5. Installing & Configuring on a Physical iPhone (Windows-Friendly)

1. **Install the signed build**:
   - **TestFlight**: Install Apple's **TestFlight** app on iPhone → accept invite → tap **Install**.
   - **Development / Ad Hoc `.ipa` from Windows**: Install via iTunes / Apple Devices app or a trusted iOS installer supporting signed `.ipa` + `.appex` extensions (ensure iPhone UDID is inside both provisioning profiles, enable **Settings → Privacy & Security → Developer Mode**, and trust your developer profile under **Settings → General → VPN & Device Management** if prompted).
2. **Enable TransKey AI Keyboard**:
   - Open **TransKey AI** app once → complete onboarding.
   - Open **iOS Settings → General → Keyboard → Keyboards → Add New Keyboard… → TransKey AI**.
   - Tap **TransKey AI** in the keyboards list → review Full Access privacy notice → toggle **Allow Full Access** ON for HTTPS translation.
3. **Configure Taiwan Gaming & Staging**:
   - In **TransKey AI → Settings**, tap **Arena of Valor Taiwan (傳說對決)** (`VI → Traditional Chinese (zh-TW) · Gaming`), confirm **Environment = Staging** and HTTPS URL, and tap **Test Translation Connection**.
4. **Run the 20-step checklist**: Record every result honestly in [docs/ARENA-OF-VALOR-TW-TEST-PLAN.md](./ARENA-OF-VALOR-TW-TEST-PLAN.md).

---

## 6. Measuring Staging Translation Latency (PowerShell)

Run the privacy-safe latency harness (prints only aggregate timings and status codes, never text or tokens):

```powershell
cd backend
$env:TRANSKEY_BENCH_URL = "https://<your-staging-host>.onrender.com"
$env:TRANSKEY_BENCH_BEARER = "<your-staging-bearer-secret>"
npm run bench:latency
```
