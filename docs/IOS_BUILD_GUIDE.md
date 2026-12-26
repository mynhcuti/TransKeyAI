# TransKey AI — Remote macOS Build & Signing Guide (Milestone 6)

Because Apple's iOS SDK (`UIKit`, `SwiftUI`, `UIInputViewController`), `xcodebuild`, code signing, and `.ipa` archiving require macOS, this repository uses **XcodeGen (`ios/project.yml`)** and **GitHub Actions (`macos-15`)** so you can code on Windows and run clean, reproducible Apple builds remotely.

> **Honest Build Status Note:** No `.ipa` has been built on this Windows machine. An actual macOS Xcode build must be executed via GitHub Actions, a cloud Mac (MacStadium, MacinCloud, AWS EC2 Mac), or a physical Mac before installing on an iPhone.

---

## 1. Requirements for macOS Builds

- **macOS**: macOS 15 (Sequoia) or newer
- **Xcode**: Xcode 16.0+ (Swift 5.9+, iOS 16.0+ deployment target)
- **XcodeGen**: Installed via `brew install xcodegen`
- **Apple Signing** (required for physical iPhone installation):
  - Either an **Apple Developer Program** account (recommended: supports 1-year Ad Hoc / Development profiles, App Groups, TestFlight, and App Store), OR
  - A free personal Apple ID via a re-signing installer (e.g., AltStore / SideStore / Sideloadly) — see **Sideloading Caveats** below.

---

## 2. Targets, Bundle IDs & Entitlements

Defined declaratively in [ios/project.yml](../ios/project.yml):

| Target | Type | Bundle Identifier | Entitlements |
| --- | --- | --- | --- |
| `TransKeyCore` | Static Library | — | Extension-safe (`APPLICATION_EXTENSION_API_ONLY = YES`) |
| `TransKeyAI` | iOS Application | `$(APP_BUNDLE_IDENTIFIER)` (default: `com.transkeyai.app`) | `com.apple.security.application-groups`: `$(APP_GROUP_IDENTIFIER)` |
| `TransKeyKeyboard` | App Extension (`com.apple.keyboard-service`) | `$(APP_BUNDLE_IDENTIFIER).keyboard` | `com.apple.security.application-groups`: `$(APP_GROUP_IDENTIFIER)` |
| `TransKeyCoreTests` | Unit Test Bundle | `$(APP_BUNDLE_IDENTIFIER).coretests` | None |

### Critical Apple Rules Enforced Here

1. **Extension Bundle ID Prefix**: `TransKeyKeyboard`'s bundle identifier **must** begin with `TransKeyAI`'s bundle identifier (`<app-id>.keyboard`).
2. **Embedding**: `TransKeyAI` embeds `TransKeyKeyboard.appex` inside `TransKey AI.app/PlugIns/TransKeyKeyboard.appex`.
3. **Matching App Groups**: Both targets must declare the exact same App Group ID (default `group.com.transkeyai.shared`) in their `.entitlements` files AND in Apple Developer Portal / provisioning profiles.
4. **`Info.plist` App Group Sync**: Both `Info.plist` files carry `TransKeyAppGroup = $(APP_GROUP_IDENTIFIER)` so `AppGroupConfig.suiteName` automatically matches custom bundle/group overrides at build time.

---

## 3. Option A — Build with GitHub Actions (No Local Mac Needed)

Push this repository to GitHub. The included workflow [.github/workflows/ios-build.yml](../.github/workflows/ios-build.yml) automatically runs on `macos-15`:

1. Runs `swift test` in `ios/` to execute all `TransKeyCoreTests` unit tests.
2. Downloads XcodeGen 2.49.1 from its official GitHub release, verifies the archive SHA-256 and generates `ios/TransKeyAI.xcodeproj`.
3. Compiles and tests `TransKeyAI` + `TransKeyKeyboard` on iOS Simulator via `xcodebuild test`.
4. When triggered manually via **Actions → iOS macOS Build & Test → Run workflow** with `package_unsigned_ipa = true`:
   - Compiles a Release `iphoneos` build with `TransKeyKeyboard.appex` embedded.
   - Packages `TransKeyAI-unsigned.ipa` and uploads it as a downloadable workflow artifact.

### Customizing Bundle ID & App Group in Workflow Dispatch

If you own a custom Apple Developer Team or bundle namespace, supply:
- `app_bundle_id`: e.g. `com.yourname.transkeyai`
- `app_group_id`: e.g. `group.com.yourname.transkeyai.shared`

---

## 4. Option B — Build Locally on a Mac (or Cloud Mac)

```bash
# 1. Install XcodeGen
brew install xcodegen

# 2. Generate Xcode project
./scripts/generate-xcode-project.sh

# 3. Run pure-Swift core unit tests
cd ios
swift test

# 4. Open in Xcode for signing & device deployment
open TransKeyAI.xcodeproj
```

In Xcode:
1. Select the **TransKeyAI** target → **Signing & Capabilities** → choose your **Team**, set a unique **Bundle Identifier**, and confirm **App Groups** (`group.<your-id>.shared`).
2. Select the **TransKeyKeyboard** target → **Signing & Capabilities** → choose the **same Team**, verify Bundle Identifier is `<main-bundle-id>.keyboard`, and select the **exact same App Group**.
3. Connect your iPhone (with Developer Mode enabled on iOS 16+), select your device, and press **Run** (`Cmd+R`) — or **Product → Archive** to export a signed Ad Hoc / Development `.ipa` or upload to **TestFlight**.

---

## 5. Sideloading & External IPA Installation Caveats

Being able to install external `.ipa` files on iPhone does **not** automatically eliminate Apple signing constraints:

1. **Both the Main App and the Keyboard Extension must be signed**: An `.ipa` containing an embedded `.appex` (`TransKeyKeyboard.appex`) requires valid signatures and provisioning profiles for **both** the main app bundle ID and the `.keyboard` extension bundle ID.
2. **App Groups with Free Apple IDs**: Free personal Apple IDs have limited App ID slots (typically 3 active apps / 10 App IDs per 7 days, and a keyboard extension counts as an additional App ID!) and may rewrite the App Group ID during re-signing. Tools like **AltStore** or **SideStore** can rewrite App Groups automatically when "Keep Extensions" is enabled; if the App Group is stripped or mismatched, `SharedSettingsStore` safely falls back to `.standard` defaults, though settings edited in the main app will not sync into the keyboard until App Groups match.
3. **7-Day Expiration (Free ID) vs 1-Year / TestFlight (Paid Apple Developer Program)**: For reliable daily use and TestFlight distribution, an Apple Developer Program membership (\$99/year) is strongly recommended.
4. **Device UDID Registration**: Ad Hoc `.ipa` distribution requires registering your iPhone's UDID in Apple Developer Portal and including it in both provisioning profiles (App + Keyboard Extension).
