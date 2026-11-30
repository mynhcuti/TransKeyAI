# TransKey AI — Testing & Validation Matrix

This document clearly separates what is validated locally on Windows, what requires macOS CI, and what requires a physical iPhone.

---

## 1. Local Validation on Windows (Executed & Verified)

| Check | Command | Scope |
| --- | --- | --- |
| iOS Structural & Static Audit | `node scripts/validate-swift-layout.mjs` | Verifies required manifests, XML `.plist`/`.entitlements` balance, `NSExtension` keys, matching App Group entitlements, `ios/project.yml` targets & embedding, Foundation-only `ios/Shared`, zero `UIApplication.shared` in `TransKeyKeyboard`, zero hardcoded secrets, and Swift lexical delimiter balance across all `.swift` files |
| Agent Skills Audit | `node scripts/validate-skills.mjs` | Verifies `.agents/skills/*/SKILL.md` structure, YAML frontmatter, required sections, cross-references in `AGENTS.md` and `.agents/README.md`, and conflict guards |
| Backend TypeScript & Tests | `cd backend && npm run typecheck && npm run build && npm test && npm audit --omit=dev` | Verifies existing backend compilation, 19 Vitest/Supertest tests, and 0 production vulnerabilities |

---

## 2. Remote macOS CI & Unit Tests (Prepared — Not Yet Executed)

> **Current Status**: `.github/workflows/ios-build.yml` is prepared and statically validated on Windows, but **has not yet been executed on GitHub Actions** because no GitHub remote is configured in this workspace yet.

Located in `ios/Tests/TransKeyCoreTests/` (configured in both `ios/Package.swift` and `ios/project.yml`):

| Test Suite | Coverage |
| --- | --- |
| `KeyboardStateMachineTests.swift` | Default lowercase, Shift single-tap auto-off, Caps Lock double-tap, slow-tap off, layout switching (`letters`/`numbers`/`symbols`), Space/Return layout restoration, auto-cap vs Caps Lock |
| `VietnameseTelexEngineTests.swift` | Common Vietnamese words, complex vowel clusters (`ươ`, `uô`, `qu-`, `gi-`), gaming English undo (`boss`, `buff`, `miss`, `gg`), tone removal (`z`), uppercase, modifier undo |
| `CompositionBufferTests.swift` | Typing deltas, backspace, safe vs unsafe replacement plans, host field clear reconciliation, restricted (`nil`) game context, secure-entry suspension, post-commit reset |
| `TranslationModelsTests.swift` | Wire `snake_case` JSON encoding/decoding, URL validation, 7 translation states |
| `TranslationAPIClientTests.swift` | `URLProtocol`-stubbed HTTP 200, empty input, 429 `Retry-After`, offline, timeout, mock client |
| `SharedSettingsStoreTests.swift` | Isolated `UserDefaults` suite load/save/reset |

### Commands to Run on macOS
```bash
cd ios
swift test
xcodegen generate
xcodebuild test -project TransKeyAI.xcodeproj -scheme TransKeyAI -destination "platform=iOS Simulator,name=iPhone 16" CODE_SIGNING_ALLOWED=NO
```

---

## 3. Physical iPhone Tests (Require Signed Device Build)

Simulator tests do **not** prove third-party keyboard behavior in real apps or games. Once built and signed on macOS, verify on a physical iPhone (full checklist in [docs/KEYBOARD_SETUP.md](./KEYBOARD_SETUP.md)):
- Enablement via **Settings → General → Keyboard → Keyboards**
- Portrait QWERTY layout, key spacing, Light & Dark mode contrast
- Lowercase default, Shift, Caps Lock, `123`, `#+=`, Space/Return layout restoration
- Single-tap and hold-to-repeat Backspace (no stuck repeat, no duplicate delete on release)
- Vietnamese Telex typing & English gaming words (`boss`, `buff`, `miss`)
- Globe key switching across installed keyboards
- Password / secure text entry fields (zero buffering)
- Offline typing with Full Access OFF
- Host app compatibility (Apple Notes, messaging apps, target game chat fields)
