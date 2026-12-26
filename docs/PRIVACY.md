# TransKey AI — Privacy & Security Architecture

Privacy is a foundational architectural constraint of TransKey AI, not an afterthought.

---

## 1. Privacy Design Principles

1. **No Passive Keystroke Collection**:
   - The keyboard extension never streams, buffers across sessions, or transmits what you type in the background.
   - Network translation requests occur **strictly** when you explicitly press the **Translate** button.
2. **No Default Storage of User Messages**:
   - The TransKey AI backend has no database and does not store original Vietnamese text or translated text.
   - The iOS app stores only your settings (target language, tone, Telex toggle, backend URL) in the App Group `UserDefaults` container.
3. **No Text Logging on Backend**:
   - Structured backend logs record only non-content operational metadata: `requestId`, `method`, `path`, `statusCode`, `durationMs`, `provider`, `sourceLanguage`, `targetLanguage`, and `textLength`.
   - Automated tests (`backend/tests/integration/translation.integration.test.ts`) explicitly verify that neither original Vietnamese text nor translated text appears in structured log output.
4. **Secure Password Field Protection**:
   - Whenever iOS reports `textDocumentProxy.isSecureTextEntry == true`, TransKey AI immediately clears and suspends its in-memory composition buffer and disables the Translate action.
5. **No Embedded AI Credentials**:
   - AI provider API keys (`GEMINI_API_KEY`, `OPENAI_API_KEY`) live only in backend environment variables and are never compiled into the iOS app or Keyboard Extension.
   - Gemini requests transmit the key in the `x-goog-api-key` HTTP header rather than URL query parameters.
6. **Zero Analytics or Behavioral Tracking**:
   - No third-party analytics SDKs, ad trackers, or telemetry beacons are included in either the iOS app or the backend.

---

## 2. Why iOS "Allow Full Access" Is Requested

Apple sandboxes all iOS Custom Keyboard Extensions tightly:
- Without **Allow Full Access**, iOS blocks outbound network connections (`URLSession`) from the keyboard extension and restricts shared container access.
- TransKey AI requests `RequestsOpenAccess = true` solely to:
  1. Read shared user preferences (Simplified vs. Traditional Chinese, tone, backend URL) from the App Group container.
  2. Send the text you explicitly chose to translate to your configured TransKey AI HTTPS backend when you tap **Translate**.
- **Typing Without Full Access**: If you keep Full Access turned OFF, TransKey AI still functions as a normal offline Vietnamese Telex keyboard. Pressing Translate explains clearly that Full Access is required for online translation (or allows offline Demo Mode testing).

---

## 3. Honest Security Boundaries & Operator Responsibilities

TransKey AI does **not** make exaggerated claims of "100% absolute privacy":

- **Upstream AI Provider Processing**: When live translation is used, the backend forwards the text you pressed Translate on to your configured AI provider (Google Gemini or an OpenAI-compatible API) over HTTPS. That provider processes the prompt according to its own terms and data retention policy.
- **Transport Security**: Always deploy the backend behind TLS/HTTPS (e.g., behind Cloudflare, Nginx/Caddy, Fly.io, Railway, or Cloud Run). The iOS Settings screen warns if a non-localhost `http://` URL is entered.
- **Rate Limiting & Abuse Protection**: The backend ships with per-IP rate limiting, strict payload size caps (`32kb` JSON / `1000` chars text), Zod schema validation, and Helmet security headers. For public production deployment, consider adding user authentication or App Attest and a Redis-backed distributed rate limiter.

## Private beta access

Pairing replaces the temporary code with a 24-hour bearer token, a device-bound renewal token and an Ed25519 private key in the shared, unlocked-device-only Keychain item. The app and keyboard renew only during pairing or a requested live operation. The renewal request sends the credential, public key, timestamp, nonce and signature to the exact configured HTTPS server. It contains no translation text. The signing key stays on the device. No session material is logged. Each renewal extends the renewal window to 90 days. Removing the item disconnects this installation. To revoke all sessions tied to the pairing code, remove its server entry and reload the service.
