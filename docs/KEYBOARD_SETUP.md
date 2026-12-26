# TransKey AI — iPhone Keyboard Setup & Physical Testing Guide (Milestone 7)

## 1. Installing and Enabling TransKey AI on iPhone

1. **Install the signed `TransKey AI` app** onto your iPhone (via Xcode, TestFlight, or a signed IPA installer that preserves app extensions).
2. **Open TransKey AI** once and complete onboarding.
3. **Configure Translation Mode** in the **Settings** tab:
   - For immediate UI testing without a backend: enable **Offline Demo Mode (Mock)**.
   - For real AI translation: disable Demo Mode, enter your deployed HTTPS backend URL (e.g., `https://transkey-api.yourdomain.com`), and tap **Test Translation Connection**.
4. **Enable the Keyboard in iOS Settings**:
   - Open **Settings → General → Keyboard → Keyboards → Add New Keyboard...**
   - Under *Third-Party Keyboards*, select **TransKey AI**.
5. **Allow Full Access (required for HTTPS translation)**:
   - Tap **TransKey AI** in the keyboards list.
   - Toggle **Allow Full Access** ON and confirm Apple's system dialog.
   - *Note: Normal Vietnamese typing still works if Full Access is OFF; only live online translation requires Full Access.*
6. **Switch to TransKey AI**:
   - Open the **Test (Sandbox)** tab inside TransKey AI (or any chat/game app).
   - Tap the text field, then tap or hold the **Globe (🌐)** key to select **TransKey AI**.

---

## 2. Physical iPhone Verification Matrix (Milestone 7)

Simulator tests do **not** prove third-party app or game chat compatibility. Run and record the following checks on a physical iPhone after building on macOS:

| # | Test Case | Expected Behavior | Status |
| --- | --- | --- | --- |
| 1 | Install Main App & launch | Onboarding appears; Settings persist across app relaunch | Pending macOS build |
| 2 | Enable Keyboard in iOS Settings | Setup tab detects keyboard enabled after returning to app | Pending macOS build |
| 3 | Normal Vietnamese Telex typing | Typing `Xin chaof, banj cos muoons laapj ddooij?` outputs `Xin chào, bạn có muốn lập đội?` | Pending macOS build |
| 4 | Gaming English words with Telex | Typing `boss`, `buff`, `miss`, `gank`, `gg` outputs clean English words | Pending macOS build |
| 5 | Shift, Caps Lock, 123, #+=, Backspace hold | All pages render cleanly in Light & Dark mode; hold-backspace repeats smoothly | Pending macOS build |
| 6 | Globe keyboard switching | Tapping/holding Globe switches cleanly to Apple/other keyboards | Pending macOS build |
| 7 | Online translation (VI → ZH-CN) | Tapping **Translate** shows spinner, then Original + Simplified Chinese translation | Pending macOS build |
| 8 | Traditional Chinese switch (`ZH (繁)`) | Tapping `VI → ZH` pill switches script and translates into Traditional Chinese | Pending macOS build |
| 9 | **Insert** action | Inserts Chinese text into host field without deleting original; clears buffer | Pending macOS build |
| 10 | **Replace** action | Deletes only tracked Vietnamese text and replaces with Chinese translation | Pending macOS build |
| 11 | **Edit** & **Retry** actions | Original text is never discarded; Retry re-requests translation cleanly | Pending macOS build |
| 12 | Offline / Airplane Mode | Displays clear offline banner preserving original text; normal typing still works | Pending macOS build |
| 13 | Full Access disabled | Displays clear Full Access guidance on Translate; normal typing continues working | Pending macOS build |
| 14 | Password / Secure field | Translation button pauses; buffer clears and does not record keystrokes | Pending macOS build |
| 15 | Messaging apps (Notes, Messages, Discord, WeChat) | Keyboard opens, translates, inserts/replaces reliably | Pending macOS build |
| 16 | Target online game chat interfaces | Document which games allow third-party keyboards and whether `Replace` or `Insert` works best | Pending macOS build |

---

## 3. Known iOS & Game Chat Compatibility Limitations

1. **Some iOS games block third-party keyboards**: iOS allows host apps to opt out via `application(_:shouldAllowExtensionPointIdentifier:)`. When a game disables third-party keyboards, iOS automatically forces Apple's built-in keyboard — no third-party keyboard can override this.
2. **Restricted `UITextDocumentProxy` context in Unity / Unreal / custom game engines**: Some games return `nil` for `documentContextBeforeInput` or handle cursor edits outside UIKit. TransKey AI uses an internal `CompositionBuffer` to track what you typed and refuses to blindly delete unknown text if synchronization is lost — always offering safe **Insert** as a fallback.
3. **Landscape mode in games**: Keyboard height is constrained tightly in landscape mode on smaller iPhones. Test both portrait and landscape chat overlays on your target device.

## 4. Private beta regression checklist

Pending physical iPhone verification with the new build. Use fictional messages only.

- With a [private session](API_DOCUMENTATION.md#private-mobile-sessions), verify the app connection and then translate from the keyboard. Remove the code and confirm both report 401 on the next live request.
- Change the base URL and verify the old session is never applied. Check a redirect returns an error without replaying the text.
- In the sandbox, start a slow translation, tap Xóa and enter another phrase. The old response must never repopulate the view. Repeat while switching target and tone.
- Change fields, move the cursor and edit outside the keyboard during translation. Verify that the old result cannot be inserted and that the first tap previews host text before sending.
- Try a long sentence in a host that truncates context. Verify the visible source before translating and ensure Replace cannot remove an unverified prefix. Try a host that never supplies readable context separately.

## v0.3.1 renewal checks (pending physical device)

- Sign both targets with matching App Groups. Pair a renewable code in Settings, then translate in the keyboard with Full Access. Check that the same session survives app restart.
- Upgrade in place from v0.3.0 before the code expires. Perform a live connection test to migrate, then verify keyboard use after 24 hours without code re-entry.
- Turn off networking before renewal. Confirm typing still works and retry succeeds after reconnecting. Removing the session must not let a delayed response recreate it.
