#!/usr/bin/env node
/**
 * Validates the TransKey AI project-level Agent Skills architecture:
 * - Folder layout (.agents/skills/<skill-name>/SKILL.md)
 * - YAML frontmatter (name, description)
 * - Name uniqueness & directory-name parity
 * - Required sections in each SKILL.md
 * - Cross-references in AGENTS.md and .agents/README.md
 */
import fs from "node:fs";
import path from "node:path";

const root = process.cwd();
const skillsRoot = path.join(root, ".agents", "skills");
const expectedSkills = [
  "ios-architecture",
  "swiftui-development",
  "ios-keyboard-extension",
  "ios-networking",
  "backend-typescript",
  "translation-engineering",
  "security-privacy-review",
  "ios-testing",
  "ui-ux-design",
  "release-engineering",
];

const requiredHeadings = [
  "## Activation Scope",
  "## Role & Responsibilities",
  "## Technical Guidelines",
  "## Project Constraints",
  "## Practical Workflow",
  "## Validation Requirements",
  "## Common Mistakes to Avoid",
];

const errors = [];

// 1. Check root AGENTS.md and .agents/README.md
const agentsMdPath = path.join(root, "AGENTS.md");
const agentsReadmePath = path.join(root, ".agents", "README.md");

if (!fs.existsSync(agentsMdPath)) errors.push("Missing AGENTS.md at repository root");
if (!fs.existsSync(agentsReadmePath)) errors.push("Missing .agents/README.md");
if (!fs.existsSync(skillsRoot)) {
  console.error("Missing .agents/skills directory");
  process.exit(1);
}

const agentsMd = fs.existsSync(agentsMdPath) ? fs.readFileSync(agentsMdPath, "utf8") : "";
const agentsReadme = fs.existsSync(agentsReadmePath) ? fs.readFileSync(agentsReadmePath, "utf8") : "";

// 2. Discover skill directories
const foundDirs = fs
  .readdirSync(skillsRoot, { withFileTypes: true })
  .filter((entry) => entry.isDirectory())
  .map((entry) => entry.name)
  .sort();

for (const expected of expectedSkills) {
  if (!foundDirs.includes(expected)) {
    errors.push(`Missing expected skill directory: .agents/skills/${expected}`);
  }
}

const seenNames = new Set();

for (const dirName of foundDirs) {
  const skillFile = path.join(skillsRoot, dirName, "SKILL.md");
  const rel = path.relative(root, skillFile);

  if (!fs.existsSync(skillFile)) {
    errors.push(`Missing SKILL.md in .agents/skills/${dirName}`);
    continue;
  }

  const content = fs.readFileSync(skillFile, "utf8");
  const fmMatch = content.match(/^---\r?\n([\s\S]*?)\r?\n---/);
  if (!fmMatch) {
    errors.push(`Missing or malformed YAML frontmatter in ${rel}`);
    continue;
  }

  const fm = fmMatch[1];
  const nameMatch = fm.match(/^name:\s*([a-z0-9-]+)\s*$/m);
  if (!nameMatch) {
    errors.push(`Missing or invalid lowercase-hyphenated 'name' in ${rel}`);
  } else {
    const skillName = nameMatch[1];
    if (skillName !== dirName) {
      errors.push(`Frontmatter name '${skillName}' does not match directory '${dirName}' in ${rel}`);
    }
    if (seenNames.has(skillName)) {
      errors.push(`Duplicate skill name '${skillName}'`);
    }
    seenNames.add(skillName);

    // Check referenced in AGENTS.md and .agents/README.md
    if (!agentsMd.includes(skillName)) {
      errors.push(`Skill '${skillName}' is not referenced in AGENTS.md`);
    }
    if (!agentsReadme.includes(skillName)) {
      errors.push(`Skill '${skillName}' is not referenced in .agents/README.md`);
    }
  }

  // Parse description (single-line or YAML folded/literal block)
  const fmLines = fm.split(/\r?\n/);
  let description = "";
  const descIdx = fmLines.findIndex((line) => /^description:\s*/.test(line));
  if (descIdx !== -1) {
    const firstVal = fmLines[descIdx].replace(/^description:\s*/, "").trim();
    if (/^[>|][+-]?$/.test(firstVal)) {
      const blockLines = [];
      for (let j = descIdx + 1; j < fmLines.length; j += 1) {
        if (/^[ \t]+/.test(fmLines[j])) {
          blockLines.push(fmLines[j].trim());
        } else {
          break;
        }
      }
      description = blockLines.join(" ").trim();
    } else {
      description = firstVal.replace(/^["']|["']$/g, "").trim();
    }
  }

  if (!description || description.length < 30) {
    errors.push(`Missing or too-short 'description' in ${rel}`);
  }

  // Validate required sections
  for (const heading of requiredHeadings) {
    if (!content.includes(heading)) {
      errors.push(`Missing required section '${heading}' in ${rel}`);
    }
  }
}

// 3. Check consistency / conflict guards across skills
const swiftUiSkill = fs.readFileSync(
  path.join(skillsRoot, "swiftui-development", "SKILL.md"),
  "utf8"
);
const kbSkill = fs.readFileSync(
  path.join(skillsRoot, "ios-keyboard-extension", "SKILL.md"),
  "utf8"
);
if (!swiftUiSkill.includes("Do **not** use SwiftUI inside `ios/TransKeyKeyboard/`")) {
  errors.push("swiftui-development should explicitly exclude ios/TransKeyKeyboard to prevent UIKit conflict");
}
if (!kbSkill.includes("UIInputViewController")) {
  errors.push("ios-keyboard-extension must reference UIInputViewController");
}

console.log(`Validated ${foundDirs.length} skills in .agents/skills/ plus AGENTS.md and .agents/README.md.`);
if (errors.length > 0) {
  console.error("Skills validation FAILED:\n" + errors.map((e) => `  - ${e}`).join("\n"));
  process.exit(1);
}

console.log("Agent Skills validation PASSED (structure, YAML frontmatter, sections, and cross-references verified).");
