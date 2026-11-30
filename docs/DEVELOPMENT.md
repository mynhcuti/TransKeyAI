# TransKey AI — Development Environment & Workflow

## 1. Environment Inspection Report (Milestone 0)

Inspected on local development machine:

| Component | Detected Status | Notes |
| --- | --- | --- |
| Operating System | Microsoft Windows 11 Home Single Language (Build 26300) | Primary coding & backend testing environment |
| Git | `git 2.56.1.windows.1` | Available |
| Node.js / npm | `node v26.11.1`, `npm 11.20.0` | Available for backend build, TypeScript checks, and Vitest test suite |
| Python | `Python 3.15.0` | Available |
| Docker | `Docker 29.8.2` | Available for containerized backend deployment |
| curl | `curl 8.22.0` | Available for endpoint verification |
| Swift Toolchain | Not installed | Swift unit tests run on macOS CI (or Windows if Swift for Windows is installed later) |
| Xcode / `xcodebuild` | Not available (requires macOS) | Cannot compile UIKit/SwiftUI iOS targets, sign binaries, or export IPAs locally on Windows |
| GitHub CLI (`gh`) | Not installed | Push via standard `git` to trigger GitHub Actions macOS builds |

---

## 2. Technical Constraints & Honest Boundaries

1. **Windows cannot compile iOS UIKit/SwiftUI targets or sign IPAs.** Apple's iOS SDK (`UIKit`, `SwiftUI`, `UIInputViewController`) and `xcodebuild` exist exclusively on macOS.
2. **Sideloading an IPA does not bypass Apple signing requirements.** Installing an IPA outside the App Store still requires valid signing (e.g., Apple Developer Program Ad Hoc / Development certificate, or a sideloading tool such as AltStore/SideStore/Sideloadly re-signing with a personal Apple ID — note that App Groups and Keyboard Extensions require matching bundle IDs and entitlements during re-signing).
3. **Why XcodeGen (`ios/project.yml`) is used instead of a hand-edited `.xcodeproj`:** Generating `.pbxproj` files manually on Windows is fragile and error-prone. `ios/project.yml` declaratively defines both targets (`TransKeyAI` and `TransKeyKeyboard`), extension embedding, entitlements, App Groups, Info.plist files, and unit tests. Running `xcodegen generate` on macOS (or in GitHub Actions) produces a clean, valid `TransKeyAI.xcodeproj` every time.

---

## 3. What Runs Where

| Task | Windows (Local) | macOS / GitHub Actions (`macos-15`) | Physical iPhone |
| --- | --- | --- | --- |
| Edit Swift, SwiftUI, UIKit, TypeScript, Docs | Yes | Yes | No |
| Backend TypeScript typecheck & build | Yes (`npm run typecheck && npm run build`) | Yes | No |
| Backend unit & HTTP integration tests | Yes (`npm test`) | Yes | No |
| iOS project structure & manifest validation | Yes (`node scripts/validate-swift-layout.mjs`) | Yes | No |
| SwiftPM core logic unit tests (`TransKeyCoreTests`) | Only if Swift for Windows is installed | Yes (`swift test`) | No |
| Generate `.xcodeproj` & compile iOS targets | No | Yes (`xcodegen` + `xcodebuild`) | No |
| Code signing & `.ipa` packaging | No | Yes (with Apple signing credentials) | No |
| Live keyboard UX, Full Access, & game chat testing | No | Simulator only (partial) | **Required** |

---

## 4. Local Development Commands

### Backend

```bash
cd backend
npm install
npm run typecheck
npm test
npm run dev
```

Test the running local backend with `curl`:

```bash
curl -X POST http://localhost:3000/v1/translate \
  -H "Content-Type: application/json" \
  -d "{\"text\":\"Xin chào, bạn có muốn lập đội cùng tôi không?\",\"source_language\":\"vi\",\"target_language\":\"zh-CN\",\"tone\":\"natural\"}"
```

### iOS Project Structure Validation (Windows)

```bash
node scripts/validate-swift-layout.mjs
```

This checks that every file referenced by `ios/project.yml` and `ios/Package.swift` exists, all `.plist` and `.entitlements` XML files are well-formed, bundle identifier prefixes and App Group identifiers match across targets, and Swift files have balanced delimiters.

---

## 5. Implementation Milestone Sequence

| Milestone | Scope | Verification Method |
| --- | --- | --- |
| Milestone 0 | Environment inspection & initial docs | Verified on Windows |
| Milestone 1 | Repo structure, XcodeGen spec, SwiftPM package, entitlements, Info.plists | `validate-swift-layout.mjs` |
| Milestone 2 | Functional Vietnamese QWERTY + Telex keyboard, buffer & `UITextDocumentProxy` coordinator | Swift unit tests (authored; run on macOS CI) + structural checks |
| Milestone 3 | Translation toolbar, panel, 7 states, Insert/Replace/Edit/Retry, mock + live API client, Main SwiftUI App | Swift unit tests + structural checks |
| Milestone 4 | Express + TypeScript backend, validation, rate limiting, privacy-safe logging, automated tests | `npm test`, `npm run typecheck`, `npm run build` on Windows |
| Milestone 5 | Gemini & OpenAI-compatible AI provider adapters, prompt engineering, edge-case tests | Vitest suite on Windows + optional live key test |
| Milestone 6 | Remote macOS build workflow (`.github/workflows/ios-build.yml`) & `IOS_BUILD_GUIDE.md` | Executed on GitHub Actions `macos-15` runner once pushed |
| Milestone 7 | Physical iPhone installation & host app/game compatibility testing | Manual verification checklist in `KEYBOARD_SETUP.md` |
| Milestone 8 | Performance, accessibility, latency, privacy & App Store readiness | Ongoing audit checklist |
