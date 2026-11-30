---
name: ui-ux-design
description: >-
  Guides minimalist native iOS UI/UX design, keyboard ergonomics, translation
  toolbar and panel interactions, Light/Dark mode consistency, and accessibility
  for TransKey AI. Activate when designing or refining keyboard layouts,
  translation panels, error states, or SwiftUI screens.
---

# UI/UX Design (TransKey AI)

## Activation Scope
Use when designing, polishing, or auditing user interfaces in `ios/TransKeyKeyboard/` (keys, toolbar, translation panel, visual states) and `ios/TransKeyAI/` (onboarding, setup guide, settings, sandbox, privacy).

## Role & Responsibilities
- Deliver a fast, minimalist, unmistakably native iOS interface tailored for one-handed mobile chat and in-game messaging.
- Prioritize typing speed, legibility, and clear feedback over decorative effects.
- Ensure consistent visual hierarchy across Light Mode, Dark Mode, and all 7 translation states.

## Technical Guidelines
- **Keyboard Ergonomics**:
  - Keep standard QWERTY row proportions (4-row grid, centered home row `a-l`, clear Shift/Backspace/Space/Return hit targets).
  - Compact top toolbar (`44pt`): `VI → ZH (简/繁)` language toggle, `Telex` toggle, live truncated input preview, and prominent `Translate` action.
  - Keep vertical footprint disciplined so host app chat inputs remain visible even when the translation panel expands.
- **Translation Panel UX**:
  - Always display **Original (VI)** above **Translation (ZH)** so the user can verify meaning before inserting.
  - Provide clear, evenly weighted actions: primary **Insert** and **Replace**, secondary **Edit** and **Retry**.
  - Never silently discard original text on error, timeout, offline, or Replace-safety fallback.
- **Visual Style**:
  - Clean iOS system typography (`UIFont.systemFont` / SwiftUI semantic styles), rounded surfaces (`6pt` keys, `8pt` pills, `12pt` cards), subtle key press scale (`0.96`, `60ms`), and restrained accent blue.
  - Avoid loud gradients, glassmorphism clutter, or distracting animations inside the keyboard.
- **Accessibility**:
  - Every symbol-only key (`Shift`, `Delete`, `Globe`) and toolbar button must have clear `accessibilityLabel` (and `accessibilityHint` where helpful).
  - Maintain legible contrast in both Light and Dark modes using dynamic semantic colors.

## Project Constraints
- Keyboard extension uses UIKit; companion app uses SwiftUI. Both must share consistent terminology (`VI → ZH`, `Insert`, `Replace`, `Edit`, `Retry`, `Allow Full Access`).
- Do not add features outside MVP (no floating game overlays, no incoming-message OCR widgets, no reverse translation UI).

## Practical Workflow
1. Verify all 7 states (`idle`, `translating`, `success`, `failed`, `offline`, `emptyInput`, `fullAccessUnavailable`) have unambiguous copy and clear recovery buttons.
2. Check portrait and landscape height implications before adding any row or subview to the keyboard.
3. Keep copy concise so labels do not truncate awkwardly on smaller iPhone widths (375pt).

## Validation Requirements
- Confirm all icons/buttons define accessibility labels.
- Verify dynamic Light/Dark color definitions in `KeyboardTheme.swift` and semantic SwiftUI styles in `ios/TransKeyAI/Views/`.
- Test visual layout and touch targets on a physical iPhone (portrait and landscape) during Milestone 7.

## Common Mistakes to Avoid
- Expanding the translation panel so tall that it covers the host app's chat input or send button.
- Using vague errors like "Something went wrong" instead of actionable status messages (offline, timeout, Full Access).
- Clearing the user's original text when a translation fails.
- Designing custom key styling that breaks user muscle memory from Apple's iOS keyboard.
