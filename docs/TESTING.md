# TransKey AI — Testing & Validation Matrix

This document clearly separates what is validated locally on Windows, what is validated on remote macOS CI, and what requires a physical iPhone.

---

## 1. Local Validation on Windows (Executed & Verified)

| Check | Command | Scope |
| --- | --- | --- |
| iOS Structural & Static Audit | `node scripts/validate-swift-layout.mjs` | Verifies required manifests, XML `.plist`/`.entitlements` balance, `NSExtension` keys, matching App Group entitlements, `ios/project.yml` targets/embedding/`INFOPLIST_FILE`/`CODE_SIGN_ENTITLEMENTS` preservation, Foundation-only `ios/Shared`, zero `UIApplication.shared` in `TransKeyKeyboard`, zero hardcoded secrets, and Swift lexical delimiter balance across all `.swift` files |
| Agent Skills Audit | `node scripts/validate-skills.mjs` | Verifies `.agents/skills/*/SKILL.md` structure, YAML frontmatter, required sections, cross-references in `AGENTS.md` and `.agents/README.md`, and conflict guards |
| Backend Lint, TypeScript, Unit & Integration Tests | `cd backend && npm run lint && npm run typecheck && npm run test:unit && npm run test:integration && npm run build && npm audit --omit=dev` | Verifies Fastify backend ESLint rules, strict TypeScript compilation, unit tests (including prompt builder, Gemini & OpenAI-compatible mocked-HTTP adapters, and 44-case evaluation dataset integrity), Fastify `inject` integration tests, production build, and 0 production vulnerabilities |
| Backend Opt-In Live Provider Evaluation | `cd backend && $env:RUN_LIVE_TRANSLATION_TESTS="true"; npm run test:live` | Strictly opt-in manual evaluation against a configured live Gemini or OpenAI-compatible endpoint (excluded from default `npm test` and CI; consumes real API quota) |

---

## 2. Remote macOS CI & Unit Tests (GitHub Actions `macos-15`)

Located in `ios/Tests/TransKeyCoreTests/` (compiled and executed by both `ios/Package.swift` and `ios/project.yml`):

| Test Suite | Coverage |
| --- | --- |
| `KeyboardStateMachineTests.swift` | Default lowercase, Shift single-tap auto-off, Caps Lock double-tap, slow-tap off, layout switching (`letters`/`numbers`/`symbols`), Space/Return layout restoration, auto-cap vs Caps Lock |
| `VietnameseTelexEngineTests.swift` | Common Vietnamese words (`khỏe`, `hòa`, `thúy`, `toán`, `sáng`), complex vowel clusters (`ươ`, `uô`, `qu-`, `gi-`), standard Telex undo & escaped gaming words (`iss` → `is`, `bosss` → `boss`, `bufff` → `buff`, `misss` → `miss`), tone removal (`z`), uppercase, modifier undo |
| `CompositionBufferTests.swift` | Typing deltas, backspace, safe vs unsafe replacement plans, host field clear reconciliation, restricted (`nil`) game context, secure-entry suspension, post-commit reset |
| `TranslationModelsTests.swift` | Wire `snake_case` JSON encoding/decoding, URL validation, placeholder `example.com` backend guard, all 6 `TranslationState` cases |
| `TranslationSessionStateMachineTests.swift` | Initial `idle` state, mode switching, input modification (`editing`), explicit translation request, duplicate request prevention, empty input guard, success/Insert deduplication/Replace preconditions, stale translation invalidation on input edit and `zh-CN`/`zh-TW` toggle, mid-flight edit ignoring late responses, failure preservation + Retry, availability resolver (`serviceNotConfigured`, `fullAccessRequired`, `offline`, `secureTextEntry`), Portrait vs Landscape compact height metrics, long multiline input/output presentation, and mock client multiline + forced error fixtures |
| `TextDocumentSessionTests.swift` | Mock `TextDocumentEditingProxy` tests for Insert at cursor preserving surrounding text, spacing rules, empty-result no-op, missing (`nil`) context insertion, safe composition replacement, cursor movement disabling Replace (0 deletions), external host mutation protection, unavailable (`nil`) context refusing Replace, untracked host text refusing Replace while allowing Insert, non-destructive local Clear, and secure-field blocking |
| `TranslationAPIClientTests.swift` | `URLProtocol`-stubbed HTTP 200, empty input, 429 `Retry-After`, offline, timeout, mock client |
| `SharedSettingsStoreTests.swift` | Isolated `UserDefaults` suite load/save/reset |

### Commands Run on macOS CI (`.github/workflows/ios-build.yml`)
```bash
plutil -lint ios/TransKeyAI/Info.plist ios/TransKeyAI/TransKeyAI.entitlements ios/TransKeyKeyboard/Info.plist ios/TransKeyKeyboard/TransKeyKeyboard.entitlements
cd ios
swift test --verbose
xcodegen generate
git diff --exit-code -- TransKeyAI/Info.plist TransKeyAI/TransKeyAI.entitlements TransKeyKeyboard/Info.plist TransKeyKeyboard/TransKeyKeyboard.entitlements
xcodebuild test -project TransKeyAI.xcodeproj -scheme TransKeyAI -destination "platform=iOS Simulator,id=<DISCOVERED_UDID>" CODE_SIGNING_ALLOWED=NO
```

---

## 3. Physical iPhone Tests (Require Signed Device Build — Milestone 7)

Simulator tests do **not** prove third-party keyboard ergonomics or compatibility in real apps and games. Once built and signed on macOS, verify on a physical iPhone (full checklist in [docs/KEYBOARD_SETUP.md](./KEYBOARD_SETUP.md)):
- Enablement via **Settings → General → Keyboard → Keyboards**
- Normal Mode ↔ Translation Mode switching without losing Shift, Telex, or typed text
- Light & Dark mode contrast across keys, toolbar, input/result panes, and status banners
- Portrait stacked panes and Landscape side-by-side compact panes (host chat box stays visible)
- Multiline long Vietnamese input and selectable long Chinese output
- Explicit Translate button disabled when empty/in-flight; stale banner after editing Vietnamese input
- Insert (with duplicate-insert guard), safe Replace, Replace-disabled fallback after moving cursor, Retry, and non-destructive Clear
- Password / secure text entry fields (zero buffering, translation disabled)
- Offline typing with Full Access OFF
- Host app compatibility (Apple Notes, messaging apps, target game chat fields)
