# TransKey AI — Physical iPhone & Arena of Valor Taiwan (傳說對決) Test Plan

This checklist strictly separates **Automated/Simulator verification**, **Physical iPhone verification**, and **Arena of Valor Taiwan (傳說對決) game-specific verification**.

> **Honest Status Notice**: No physical iPhone or Arena of Valor Taiwan testing has been executed yet (development runs on Windows 11 with remote macOS CI Simulator builds). Every physical-device and game-specific row below is honestly marked **`Not tested`** until run on a real signed iPhone build.

---

## 1. Test Boundary Separation

| Layer | What It Proves | What It Cannot Prove |
| --- | --- | --- |
| **Automated Unit / Integration (`swift test`, `vitest`)** | State machine, Telex engine, Insert/Replace safety, ephemeral `URLSession` config, API contract, error mapping, privacy log redaction | iOS keyboard host behavior, real game keyboard policies, touch ergonomics |
| **iOS Simulator (`xcodebuild test` on macOS CI)** | Compilation of `TransKeyAI` + embedded `TransKeyKeyboard.appex`, `Info.plist`/App Group/entitlements integrity | Real device memory limits, real Full Access networking, third-party game compatibility |
| **Physical iPhone (Signed Build)** | Real typing ergonomics, Full Access OFF/ON, HTTPS latency, Light/Dark mode, Portrait/Landscape, Notes/Messaging apps | Specific game chat compatibility until tested inside that game |
| **Arena of Valor Taiwan (傳說對決)** | Whether the game exposes supported text fields for third-party keyboards in lobby, team, and match chat | Never overrides OS or game restrictions |

---

## 2. Pre-Test Setup (Controlled Development / Staging Environment)

1. Build and sign both `TransKeyAI` and `TransKeyKeyboard.appex` on macOS with matching Team and App Group (`group.com.transkeyai.shared`).
2. Start the TransKey AI backend over HTTPS (or local LAN HTTPS tunnel for dev) with a real AI provider (`TRANSLATION_PROVIDER=gemini`, `openai-compatible`, or `ollama`) — **never** embed static production secrets in the iOS app.
3. Open **TransKey AI → Settings**:
   - Tap **Arena of Valor Taiwan (傳說對決)** preset (`VI → Traditional Chinese (zh-TW) · Gaming`).
   - Turn **Offline Demo Mode (Mock)** OFF.
   - Select the matching **Environment** (`Development` / `Staging` / `Production`) and enter your backend URL.
   - Tap **Test Translation Connection** and verify Traditional Chinese output.
4. Open **iOS Settings → General → Keyboard → Keyboards → Add New Keyboard → TransKey AI**, then toggle **Allow Full Access** ON (test OFF separately in step 16).

---

## 3. Physical iPhone & Arena of Valor Taiwan (傳說對決) 20-Step Checklist

Record each result strictly as **`Passed`**, **`Failed`**, **`Blocked`**, or **`Not tested`**:

| # | Scenario | Steps & Expected Result | Result | Notes |
| --- | --- | --- | --- | --- |
| 1 | Install application | Install signed `TransKey AI` on physical iPhone and launch onboarding | `Not tested` | Requires macOS signed build |
| 2 | Enable keyboard | Enable `TransKey AI` in iOS Settings → Keyboards; verify companion app detects enabled state | `Not tested` | |
| 3 | Review Full Access settings | Verify privacy screen accurately explains Full Access scope; toggle Full Access ON | `Not tested` | |
| 4 | Open Arena of Valor Taiwan (傳說對決) | Launch game normally (no unauthorized tools, overlays, or automation) | `Not tested` | |
| 5 | Locate supported chat field | Open a supported chat input (world/lobby/friend/team chat) | `Not tested` | Record if game forces system keyboard (`Blocked`) |
| 6 | Switch to TransKey AI | Tap/hold Globe (🌐) key to switch into `TransKey AI` | `Not tested` | |
| 7 | Enter Vietnamese text | Type Vietnamese with Telex (e.g., `Tập trung ăn rồng, đừng đi lẻ!`) — verify zero auto-translation while typing | `Not tested` | |
| 8 | Press Translate | Explicitly tap **Translate**; verify single request, loading spinner, **Cancel** available, no duplicate calls | `Not tested` | |
| 9 | Review Traditional Chinese output | Verify natural Taiwan `zh-TW` gaming phrasing (no Mainland-only terms, no meta prefixes, original VI preserved) | `Not tested` | |
| 10 | Insert translated text | Tap **Insert**; verify Traditional Chinese inserts at cursor without deleting unrelated text, button becomes `"Inserted"` | `Not tested` | |
| 11 | Verify text in game field | Confirm inserted Traditional Chinese appears accurately in the game's input field before user manually taps Send | `Not tested` | |
| 12 | Test safe Replace | Type a tracked Vietnamese phrase, translate, tap **Replace** only when enabled; confirm only tracked text is replaced; confirm Replace disables if cursor moves or context is `nil` | `Not tested` | |
| 13 | Verify cursor behavior | Move cursor mid-sentence in host field; confirm Replace disables safely with guidance to use Insert | `Not tested` | |
| 14 | Verify keyboard switching | Switch back to Apple Vietnamese / English keyboard via Globe key without crash or stuck state | `Not tested` | |
| 15 | Verify keyboard dismissal | Dismiss keyboard during idle and during active loading request; confirm request cancels cleanly with no stuck spinner on reopen | `Not tested` | |
| 16 | Failure scenarios | Test: (a) Full Access OFF (offline typing still works), (b) Airplane Mode, (c) unreachable backend URL, (d) backend `503`/`504`/`429`, (e) password field (buffer paused) | `Not tested` | |
| 17 | Portrait orientation | Verify Normal & Translation mode height, readability, Light/Dark contrast, and touch targets in Portrait | `Not tested` | |
| 18 | Landscape orientation | Verify compact side-by-side Input/Result panes in Landscape so game chat box remains visible | `Not tested` | |
| 19 | Lobby & Team chat | Verify full flow in Arena of Valor Taiwan lobby chat and pre-match team chat | `Not tested` | |
| 20 | In-game match chat | Test **only if** the match chat exposes a standard iOS text input allowing third-party keyboards; mark `Blocked` honestly if the game restricts custom keyboards during matches | `Not tested` | Never bypass OS/game restrictions |

---

## 3B. Arena of Valor Taiwan (傳說對決) Per-Environment Compatibility Matrix

Record each environment independently (`Passed` / `Failed` / `Blocked` / `Not tested`):

| Check | Lobby Chat | Team Chat | In-Game Match Chat |
| --- | --- | --- | --- |
| Can TransKey AI keyboard be selected? | `Not tested` | `Not tested` | `Not tested` |
| Does the keyboard appear? | `Not tested` | `Not tested` | `Not tested` |
| Can Vietnamese (Telex) be typed? | `Not tested` | `Not tested` | `Not tested` |
| Does Translate work (`vi` → `zh-TW`, `gaming`)? | `Not tested` | `Not tested` | `Not tested` |
| Does Traditional Chinese result appear cleanly? | `Not tested` | `Not tested` | `Not tested` |
| Does Insert work? | `Not tested` | `Not tested` | `Not tested` |
| Does Replace work safely (or disable when context is `nil`)? | `Not tested` | `Not tested` | `Not tested` |
| Is the keyboard dismissed unexpectedly? | `Not tested` | `Not tested` | `Not tested` |
| Are there layout or orientation issues (Portrait/Landscape)? | `Not tested` | `Not tested` | `Not tested` |

---

## 4. Platform & Game Compatibility Guardrails
- TransKey AI uses **only** Apple's official `UIInputViewController` and `UITextDocumentProxy` APIs.
- No OCR, no screen capture, no memory access, no clipboard substitution, no gameplay automation, and no bypassing of anti-cheat or iOS keyboard restrictions.
