# TransKey AI — Project Agent Skills System

This directory holds **project-level Antigravity Agent Skills** tailored specifically to TransKey AI. Each skill is a focused, reusable instruction module stored under `.agents/skills/<skill-name>/SKILL.md`.

See the root [AGENTS.md](../AGENTS.md) for project-wide rules, milestone sequencing, and the skill selection matrix.

---

## Directory Structure

```text
.agents/
├── README.md
└── skills/
    ├── backend-typescript/SKILL.md
    ├── ios-architecture/SKILL.md
    ├── ios-keyboard-extension/SKILL.md
    ├── ios-networking/SKILL.md
    ├── ios-testing/SKILL.md
    ├── release-engineering/SKILL.md
    ├── security-privacy-review/SKILL.md
    ├── swiftui-development/SKILL.md
    ├── translation-engineering/SKILL.md
    └── ui-ux-design/SKILL.md
```

---

## Skills Inventory

| Skill | Focus Area |
| --- | --- |
| `ios-architecture` | Native iOS targets (`TransKeyCore`, `TransKeyAI`, `TransKeyKeyboard`), App Groups, Swift organization, extension safety |
| `swiftui-development` | Companion Main App (`ios/TransKeyAI/`), SwiftUI navigation, state management, Light/Dark mode, accessibility |
| `ios-keyboard-extension` | `UIInputViewController`, `UITextDocumentProxy`, Vietnamese Telex input, `CompositionBuffer`, Insert/Replace, Globe key, Full Access |
| `ios-networking` | `URLSession`, `async/await`, cancellation, timeouts, error mapping, reachability, Keyboard Extension network rules |
| `backend-typescript` | Node.js + strict TypeScript Express REST API, Zod validation, rate limiting, env config, privacy-safe logging |
| `translation-engineering` | VI → ZH (`zh-CN` / `zh-TW`), conversational & gaming chat prompts, output sanitization, AI provider adapters |
| `security-privacy-review` | API key isolation, zero passive capture, Full Access boundaries, secure fields, HTTPS, backend hardening |
| `ios-testing` | Vitest/Supertest backend tests, XCTest core logic tests, Windows structural validator, macOS CI & iPhone test checklists |
| `ui-ux-design` | Minimalist iOS design, keyboard ergonomics, 7-state translation panel UX, Light/Dark contrast, accessibility |
| `release-engineering` | XcodeGen (`project.yml`), GitHub Actions `macos-15` builds, signing, provisioning, IPA packaging, release checklists |

---

## How Antigravity Discovers & Uses These Skills

1. **Automatic Workspace Discovery**: Antigravity walks up to the Git repository root and discovers `.agents/skills/*/SKILL.md` and root `AGENTS.md` at highest workspace priority.
2. **Progressive Disclosure**: Only each skill's YAML `name` and `description` are loaded initially. Full instructions are read on demand when a prompt matches the skill's scope.
3. **Explicit Invocation**: You can ask Antigravity directly in chat to apply one or more skills — for example:
   - *"Use the `ios-keyboard-extension` and `ui-ux-design` skills to refine the translation panel."*
   - *"Run a `security-privacy-review` on `backend/` before deployment."*
   - *"Using `backend-typescript` and `translation-engineering`, add a DeepSeek preset."*
4. **Implicit Activation**: When you describe a task matching a skill's `description` (e.g., editing `ios/TransKeyKeyboard/` or `backend/`), Antigravity reads the corresponding `SKILL.md` before proceeding.

> Note: Skills are structured engineering runbooks, not autonomous background agents. They do not automatically run in parallel on their own.

---

## Authoring & Validating Skills

Every skill in `.agents/skills/<skill-name>/SKILL.md` must:
- Match its directory name in lowercase hyphenated YAML `name`.
- Provide a clear third-person `description` stating what it covers and when to activate it.
- Include concise sections for: Activation Scope, Role & Responsibilities, Technical Guidelines, Project Constraints, Practical Workflow, Validation Requirements, and Common Mistakes to Avoid.
- Remain consistent with [AGENTS.md](../AGENTS.md) and other project skills.

Validate all skills locally from the repository root:

```bash
node scripts/validate-skills.mjs
```
