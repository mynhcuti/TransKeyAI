# TransKey AI — Native iOS AI Translation Keyboard

**Type Vietnamese. Choose one of 12 translation targets. Insert directly into the conversation.**

TransKey AI is a native iOS application and Custom Keyboard Extension (`UIInputViewController`) that lets Vietnamese speakers type Vietnamese naturally (with built-in Telex support), translate to Chinese (Simplified or Traditional), English, Japanese, Korean, Thai, Indonesian, French, German, Spanish, Portuguese or Russian via a privacy-first backend, and insert or replace the translated text directly in any iOS host application that supports third-party keyboards (such as game chat fields and messaging apps).

---

## Private beta access

For a backend using bearer authentication, follow the [private session setup](docs/API_DOCUMENTATION.md#private-mobile-sessions). In v0.3.1 the app and keyboard share a device-local Keychain record. Pair with a renewable code once or migrate a valid v0.3.0 code on first live use. Access lasts 24 hours and renews on demand with a device signature. Re-pair after 90 days without renewal. Keep the backend secret and provider keys on the server.

## Key Features

- **Native iOS Custom Keyboard (`TransKeyKeyboard`)**:
  - Built with `UIKit` (`UIInputViewController`, `UITextDocumentProxy`, Auto Layout) for fast startup and low memory footprint inside iOS keyboard extension limits.
  - Built-in **Vietnamese Telex input engine** (diacritics, tone placement, undo-on-double-key, uppercase handling) plus standard QWERTY, numbers, symbols, Shift/Caps Lock, hold-to-repeat Backspace, and Apple-compliant Globe keyboard switching.
  - Works offline for normal Vietnamese typing even without Full Access or network connectivity.
- **In-Keyboard Translation Workflow (Milestone 3 UI/UX)**:
  - Smooth switching between **Normal Vietnamese Keyboard Mode** (`44pt` toolbar + 4-row QWERTY) and **Translation Mode** (compact header, multiline Vietnamese input pane, selectable multiline translation result pane, contextual actions, and the same shared keyboard rows below).
  - Adaptive **Portrait** (stacked panes) and **Landscape** (side-by-side compact panes) layout with full Light/Dark theme support.
  - Explicit state machine (`idle`, `editing` with stale-translation invalidation, `translating` with duplicate-request lock, `translated` with Insert deduplication & Replace preconditions, `translationFailed` with Retry, and `unavailable` for unconfigured/offline/Full Access/secure fields).
  - Safe `TextDocumentSession` + `CompositionBuffer` Insert/Replace guarantees (never deletes arbitrary surrounding text or unverified `nil`-context host text) and clearly labeled offline `MockTranslationClient` preview mode.
- **Native SwiftUI Companion App (`TransKeyAI`)**:
  - Step-by-step onboarding and interactive keyboard activation guide.
  - Target selection (`zh-CN` Simplified default, `zh-TW` Traditional), translation tone (`natural`, `casual`, `polite`, `gaming`), Telex toggle, and backend endpoint settings synced via **App Groups**.
  - Built-in Translation Sandbox to verify keyboard behavior immediately.
  - Clear Privacy disclosure.
- **Privacy-First Translation Backend (`backend/` — Milestones 4 & 5)**:
  - Node.js LTS + strict TypeScript + **Fastify 5** REST API (`GET /health`, `GET /v1/health`, `POST /v1/translate`) with OpenAPI 3.1 specification (`backend/docs/openapi.yaml`) and multi-stage non-root `Dockerfile`.
  - Real AI translation adapters for **Google Gemini** (`x-goog-api-key` header) and **OpenAI-compatible Chat Completions** endpoints behind `TranslationProvider`, plus deterministic `MockTranslationProvider` (dev/test only) and fail-closed `UnavailableTranslationProvider` (`503`).
  - Multilingual translation with specialized Vietnamese → Chinese (`zh-CN` / `zh-TW`) conversational & gaming prompt engineering (`natural`, `casual`, `polite`, `gaming`), prompt-injection isolation, safe output normalization, bounded retries, strict Zod validation, configurable auth boundary, fixed-window rate limiting, and privacy-safe structured logging (never logs user text, translations, or API keys).
- **Reproducible Remote macOS Build**:
  - `ios/project.yml` (XcodeGen specification) + `.github/workflows/ios-build.yml` for automated macOS builds, Swift unit tests, and Xcode compilation without requiring a local Mac.

---

## Repository Structure

```text
.
├── AGENTS.md                # Project-wide engineering rules & skill routing guide
├── .agents/
│   ├── README.md            # Project Agent Skills documentation
│   └── skills/              # 10 specialized Antigravity skills for TransKey AI
├── .github/workflows/       # GitHub Actions CI for backend (Ubuntu) and iOS (macOS)
├── backend/                 # Node.js + TypeScript translation backend & tests
│   ├── src/
│   └── tests/
├── docs/                    # Architecture, Development, iOS Build, Setup, API, Privacy
├── ios/
│   ├── project.yml          # XcodeGen project definition (Main App + Keyboard Extension + Tests)
│   ├── Package.swift        # SwiftPM package for TransKeyCore logic & unit tests
│   ├── Shared/              # Shared models, Telex engine, CompositionBuffer, API client, App Group store
│   ├── TransKeyAI/          # SwiftUI Main App target
│   ├── TransKeyKeyboard/    # UIKit Custom Keyboard Extension target
│   └── Tests/               # XCTest unit tests for core keyboard & translation logic
└── scripts/                 # macOS XcodeGen helper, Swift layout validator & skills validator
```

---

## Quick Start

### 1. Run and Test the Backend (Windows PowerShell / macOS / Linux)

```powershell
cd backend
Copy-Item .env.example .env
npm ci
npm run lint
npm run typecheck
npm test
npm run build
npm run dev
```

By default `backend/.env.example` sets `TRANSLATION_PROVIDER=mock` and `AUTH_MODE=disabled` for explicit local development without external API keys. Production mode rejects both `TRANSLATION_PROVIDER=mock` and `AUTH_MODE=disabled` at startup. See [backend/README.md](backend/README.md) and [docs/MILESTONE-4-BACKEND.md](docs/MILESTONE-4-BACKEND.md).

### 2. Validate iOS Project Structure & Agent Skills Locally (Windows)

```bash
node scripts/validate-swift-layout.mjs
node scripts/validate-skills.mjs
```

### 3. Build and Test the iOS App (macOS / GitHub Actions)

Native iOS builds, code signing, and IPA packaging require macOS and Xcode. See:
- [docs/DEVELOPMENT.md](docs/DEVELOPMENT.md) — Environment constraints and Windows-to-macOS workflow
- [docs/IOS_BUILD_GUIDE.md](docs/IOS_BUILD_GUIDE.md) — XcodeGen, App Groups, signing, GitHub Actions, and IPA installation
- [docs/KEYBOARD_SETUP.md](docs/KEYBOARD_SETUP.md) — Enabling TransKey AI on iPhone and physical-device testing checklist

---

## Agent Skills System

This repository ships with 10 specialized project-level Antigravity skills under `.agents/skills/` and project rules in [AGENTS.md](AGENTS.md). See [.agents/README.md](.agents/README.md) for the complete inventory, discovery rules, and usage examples.

---

## Documentation

| Document | Purpose |
| --- | --- |
| [AGENTS.md](AGENTS.md) | Project-wide engineering rules, milestone rules, and skill selection matrix |
| [.agents/README.md](.agents/README.md) | Project Agent Skills inventory, structure, and Antigravity activation guide |
| [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) | System architecture, targets, data flow, buffer & security design |
| [docs/MILESTONE-1-KEYBOARD.md](docs/MILESTONE-1-KEYBOARD.md) | Milestone 1 native keyboard foundation, state machine, Telex & audit fixes |
| [docs/MILESTONE-3-TRANSLATION-UI.md](docs/MILESTONE-3-TRANSLATION-UI.md) | Milestone 3 translation mode UI/UX, state flow, safe Insert/Replace, mock boundary |
| [docs/MILESTONE-4-BACKEND.md](docs/MILESTONE-4-BACKEND.md) | Milestone 4 Fastify REST API, auth boundary, rate limiting, OpenAPI & Docker |
| [docs/MILESTONE-5-AI-PROVIDERS.md](docs/MILESTONE-5-AI-PROVIDERS.md) | Milestone 5 Gemini, OpenAI-compatible & Ollama adapters, prompt engineering & evaluation dataset |
| [docs/MILESTONE-6-IOS-INTEGRATION.md](docs/MILESTONE-6-IOS-INTEGRATION.md) | Milestone 6 end-to-end iOS API integration, Taiwan gaming preset & extension networking |
| [docs/MILESTONE-7-RELEASE-AND-STAGING.md](docs/MILESTONE-7-RELEASE-AND-STAGING.md) | Milestone 7 HTTPS staging deployment, signed iOS CI workflow & Windows install guide |
| [docs/ARENA-OF-VALOR-TW-TEST-PLAN.md](docs/ARENA-OF-VALOR-TW-TEST-PLAN.md) | Physical iPhone & Arena of Valor Taiwan (傳說對決) 20-step manual test checklist |
| [backend/README.md](backend/README.md) | Backend local setup on Windows PowerShell, scripts, security & Docker guide |
| [docs/IOS-SETUP.md](docs/IOS-SETUP.md) | macOS XcodeGen setup, signing, App Groups, and iPhone keyboard enablement |
| [docs/TESTING.md](docs/TESTING.md) | Windows static checks, macOS XCTest suites, and physical iPhone test matrix |
| [docs/DEVELOPMENT.md](docs/DEVELOPMENT.md) | Environment audit, Windows/macOS split workflow, local validation |
| [docs/API_DOCUMENTATION.md](docs/API_DOCUMENTATION.md) | `POST /v1/translate` and `GET /health` API contracts & error codes |
| [docs/IOS_BUILD_GUIDE.md](docs/IOS_BUILD_GUIDE.md) | Remote macOS build pipeline, XcodeGen, signing, App Groups, IPA |
| [docs/KEYBOARD_SETUP.md](docs/KEYBOARD_SETUP.md) | iPhone keyboard setup, Full Access, and physical-device test matrix |
| [docs/PRIVACY.md](docs/PRIVACY.md) | Privacy architecture, Full Access explanation, and limitations |

---

## Honest Platform Note

- **Backend**: Built, type-checked, and tested natively on Windows with Node.js.
- **iOS (`TransKeyAI` + `TransKeyKeyboard`)**: Authored cleanly in Swift/SwiftUI/UIKit with an XcodeGen spec (`ios/project.yml`) and SwiftPM test target (`ios/Package.swift`), and verified structurally on Windows. Actual `xcodebuild` compilation, `XCTest` execution, code signing, and `.ipa` packaging **must** run on macOS (e.g., via the included GitHub Actions `macos-15` workflow or a cloud Mac).
- **Host App Compatibility**: iOS allows individual apps (and some games or secure password fields) to disable third-party keyboards or restrict `UITextDocumentProxy` context. TransKey AI handles those limitations gracefully and never guarantees compatibility with every third-party game.
