---
name: release-engineering
description: >-
  Guides remote macOS CI builds, XcodeGen project generation, bundle IDs, App
  Groups, Apple code signing, provisioning profiles, unsigned/signed IPA
  packaging, and release readiness for TransKey AI. Activate when editing
  .github/workflows/, ios/project.yml, scripts/, entitlements, or release docs.
---

# Release Engineering (TransKey AI)

## Activation Scope
Use when configuring or updating `ios/project.yml`, `.github/workflows/ios-build.yml`, `.github/workflows/backend-ci.yml`, `scripts/generate-xcode-project.sh`, `Info.plist`, `.entitlements`, or `docs/IOS_BUILD_GUIDE.md`.

## Role & Responsibilities
- Keep the Windows-authored iOS codebase reproducibly buildable on macOS (GitHub Actions `macos-15`, cloud Mac, or local Mac).
- Ensure target embedding, bundle ID hierarchy, App Groups entitlements, and signing requirements conform strictly to Apple rules.
- Maintain transparent, honest build status and release checklists.

## Technical Guidelines
- **XcodeGen as Source of Truth**:
  - Maintain `ios/project.yml` cleanly so `xcodegen generate` creates `TransKeyAI.xcodeproj` deterministically with 4 targets: `TransKeyCore` (static library), `TransKeyAI` (application), `TransKeyKeyboard` (app-extension, embedded into `TransKeyAI`), and `TransKeyCoreTests` (unit test bundle).
  - Parameterize `APP_BUNDLE_IDENTIFIER` and `APP_GROUP_IDENTIFIER` via build settings so teams can override them cleanly at build time.
- **Apple Signing & Entitlements Invariants**:
  - Main App bundle ID: `$(APP_BUNDLE_IDENTIFIER)` (default `com.transkeyai.app`).
  - Extension bundle ID: `$(APP_BUNDLE_IDENTIFIER).keyboard`.
  - Both targets require matching `com.apple.security.application-groups` entitlements and separate matching provisioning profiles (App + Extension) for device deployment.
- **CI Pipeline (`.github/workflows/ios-build.yml`)**:
  - Step 1: Select Xcode 16+ on `macos-15`.
  - Step 2: Run `swift test` in `ios/`.
  - Step 3: Run `xcodegen generate` and `xcodebuild test` on iOS Simulator.
  - Step 4 (manual `workflow_dispatch`): Optionally build Release `iphoneos` archive, verify `PlugIns/TransKeyKeyboard.appex` is embedded, and package `TransKeyAI-unsigned.ipa` for external signing workflows.
- **Sideloading & App Store Readiness**:
  - Document honestly that external IPA installers still require signing both the app and `.appex` extension and preserving matching App Group entitlements.
  - Keep version/build numbers (`MARKETING_VERSION`, `CURRENT_PROJECT_VERSION`), `AppIcon` assets, and privacy disclosures ready for TestFlight / App Store submission.

## Project Constraints
- Never fabricate or claim a successful Xcode build or signed `.ipa` on Windows.
- Never commit certificates (`.p12`, `.cer`), private keys (`.key`, `.pem`), or `.mobileprovision` files to the repository.

## Practical Workflow
1. Update `ios/project.yml`, `.plist`, `.entitlements`, or workflow YAML cleanly.
2. Run `node scripts/validate-swift-layout.mjs` on Windows to verify manifests and App Group parity.
3. Update `docs/IOS_BUILD_GUIDE.md` if bundle IDs, Xcode versions, signing steps, or workflow inputs change.
4. Trigger GitHub Actions `macos-15` after pushing and verify actual `swift test` and `xcodebuild` logs.

## Validation Requirements
- `node scripts/validate-swift-layout.mjs` passes locally on Windows.
- `.github/workflows/*.yml` syntax is valid and references existing paths/scripts.
- Actual iOS build success may only be claimed after inspecting real `xcodebuild` output from macOS.

## Common Mistakes to Avoid
- Forgetting `embed: true` on the `TransKeyKeyboard` dependency in `ios/project.yml` (keyboard won't appear in iOS Settings).
- Mismatched App Group IDs between `TransKeyAI.entitlements`, `TransKeyKeyboard.entitlements`, and `Info.plist` (`TransKeyAppGroup`).
- Assuming an unsigned `.ipa` installs directly on a non-jailbroken iPhone without re-signing both targets.
- Checking generated `ios/TransKeyAI.xcodeproj/xcuserdata` or signing secrets into Git.
