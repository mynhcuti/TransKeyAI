# iOS Setup, macOS Build & iPhone Installation Guide

This guide covers everything needed to generate the Xcode project, build **TransKey AI** on macOS, sign both targets, and enable the custom keyboard on a physical iPhone.

For detailed GitHub Actions and sideloading caveats, also see [docs/IOS_BUILD_GUIDE.md](./IOS_BUILD_GUIDE.md) and [docs/KEYBOARD_SETUP.md](./docs/KEYBOARD_SETUP.md).

---

## 1. Required macOS & Apple Toolchain

Windows cannot compile iOS `UIKit`/`SwiftUI` targets or sign `.ipa` packages. You need one of:
- **GitHub Actions `macos-15` runner** (workflow included at `.github/workflows/ios-build.yml`)
- **Cloud Mac** (MacStadium, MacinCloud, AWS EC2 Mac)
- **Physical Mac**

Required versions:
- **macOS**: 15 (Sequoia) or newer
- **Xcode**: 16.0+ (Swift 5.9+, iOS 16.0+ SDK)
- **XcodeGen**: `brew install xcodegen`

---

## 2. Generating the Xcode Project on macOS

```bash
brew install xcodegen
./scripts/generate-xcode-project.sh
```

This reads `ios/project.yml` and generates `ios/TransKeyAI.xcodeproj` with 4 targets:
1. `TransKeyCore` (static library, Foundation-only, `APPLICATION_EXTENSION_API_ONLY = YES`)
2. `TransKeyAI` (Main SwiftUI App, embeds `TransKeyKeyboard.appex`)
3. `TransKeyKeyboard` (UIKit Keyboard Extension, `com.apple.keyboard-service`)
4. `TransKeyCoreTests` (`XCTest` unit test bundle)

---

## 3. Apple Developer Signing & App Groups Configuration

Before deploying to a physical iPhone:
1. Open `ios/TransKeyAI.xcodeproj` in Xcode.
2. Select **TransKeyAI** → **Signing & Capabilities**:
   - Choose your Apple Developer **Team**.
   - Set a unique **Bundle Identifier** (e.g., `com.yourorg.transkeyai`).
   - Confirm **App Groups** (`group.com.yourorg.transkeyai.shared`).
3. Select **TransKeyKeyboard** → **Signing & Capabilities**:
   - Choose the **same Team**.
   - Set **Bundle Identifier** strictly to `<main-bundle-id>.keyboard` (Apple requirement).
   - Select the **exact same App Group**.
4. Ensure both `Info.plist` files resolve `TransKeyAppGroup` to the same App Group ID (automatic via `$(APP_GROUP_IDENTIFIER)` in `ios/project.yml`).

> **Note on External IPA Installation**: Installing an `.ipa` outside the App Store still requires valid signing of **both** `TransKeyAI` and `TransKeyKeyboard.appex` plus matching App Group entitlements.

---

## 4. Building & Running on a Physical iPhone

### Via Xcode (Direct USB / Wi-Fi)
1. Enable **Developer Mode** on iPhone (**Settings → Privacy & Security → Developer Mode**).
2. Connect the iPhone, select it as the run destination, and run the **TransKeyAI** scheme (`Cmd + R`).

### Via GitHub Actions (Remote macOS — Triggered from Windows)

From your Windows repository root (once you create a GitHub repository):

```powershell
git add .
git commit -m "chore: initial TransKey AI foundation and macOS CI workflow"
git remote add origin https://github.com/<your-username>/<your-repo>.git
git push -u origin main
```

Pushing to `main` automatically triggers **Actions → iOS macOS Build & Test** on `macos-15`, which:
1. Selects Xcode 16+ and prints `xcodebuild -version` and `swift --version`.
2. Lints all `.plist` and `.entitlements` files with `plutil -lint`.
3. Runs `swift test --verbose` in `ios/` (all 8 `TransKeyCoreTests` suites).
4. Installs XcodeGen (`xcodegen --version`), runs `xcodegen generate`, verifies tracked `Info.plist`/`.entitlements` files were not overwritten, and checks targets via `xcodebuild -list`.
5. Dynamically discovers an available iPhone Simulator via `xcrun simctl list devices available -j` (never hardcoding a specific device name).
6. Compiles `TransKeyAI` + `TransKeyKeyboard` and executes `xcodebuild test` with `CODE_SIGNING_ALLOWED=NO`.
7. Verifies `TransKey AI.app/PlugIns/TransKeyKeyboard.appex` exists and checks `CFBundleIdentifier`, `TransKeyAppGroup`, and `NSExtensionPointIdentifier` via `PlistBuddy`.
8. Optionally, via **Actions → iOS macOS Build & Test → Run workflow** with `package_unsigned_ipa = true`, packages `TransKeyAI-unsigned.ipa` as a workflow artifact.

---

## 5. Enabling TransKey AI Keyboard on iPhone

iOS never allows an app to enable its own keyboard extension programmatically. After installing the app:
1. Open **TransKey AI** once to review onboarding.
2. Open **iOS Settings → General → Keyboard → Keyboards → Add New Keyboard...**
3. Select **TransKey AI**.
4. *(Optional for offline typing; required later for online translation)* Tap **TransKey AI** in the keyboards list and toggle **Allow Full Access** ON.
5. Open any text field (such as the **Test** sandbox tab inside TransKey AI or Apple Notes) and tap or hold the **Globe (🌐)** key to switch to **TransKey AI**.
