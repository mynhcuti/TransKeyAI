#!/usr/bin/env node
/**
 * Local structural validator for the iOS project when developing on Windows.
 * Note: This does NOT replace macOS Xcode compilation (`xcodebuild`).
 * It verifies file integrity, plist/entitlements XML structure, App Group alignment,
 * SwiftPM target layout, and basic Swift syntax balance.
 */
import fs from "node:fs";
import path from "node:path";

const root = process.cwd();
const iosDir = path.join(root, "ios");

const errors = [];
const warnings = [];

function checkExists(relPath) {
  const full = path.join(root, relPath);
  if (!fs.existsSync(full)) {
    errors.push(`Missing required file or directory: ${relPath}`);
    return false;
  }
  return true;
}

function walkFiles(dir, ext) {
  const results = [];
  if (!fs.existsSync(dir)) return results;
  for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
    const full = path.join(dir, entry.name);
    if (entry.isDirectory()) {
      results.push(...walkFiles(full, ext));
    } else if (entry.name.endsWith(ext)) {
      results.push(full);
    }
  }
  return results;
}

// 1. Verify required manifests
const requiredPaths = [
  "ios/project.yml",
  "ios/Package.swift",
  "ios/TransKeyAI/Info.plist",
  "ios/TransKeyAI/TransKeyAI.entitlements",
  "ios/TransKeyKeyboard/Info.plist",
  "ios/TransKeyKeyboard/TransKeyKeyboard.entitlements",
  "ios/Shared",
  "ios/TransKeyAI",
  "ios/TransKeyKeyboard",
  "ios/Tests/TransKeyCoreTests",
];

for (const rel of requiredPaths) {
  checkExists(rel);
}

// 2. Verify XML plist / entitlements structure and matching App Groups
const plistFiles = [
  "ios/TransKeyAI/Info.plist",
  "ios/TransKeyAI/TransKeyAI.entitlements",
  "ios/TransKeyKeyboard/Info.plist",
  "ios/TransKeyKeyboard/TransKeyKeyboard.entitlements",
];

for (const rel of plistFiles) {
  const full = path.join(root, rel);
  if (!fs.existsSync(full)) continue;
  const content = fs.readFileSync(full, "utf8");
  if (!content.includes("<plist version=\"1.0\">") || !content.includes("</plist>")) {
    errors.push(`Invalid plist wrapper in ${rel}`);
  }
  const openDict = (content.match(/<dict>/g) || []).length;
  const closeDict = (content.match(/<\/dict>/g) || []).length;
  if (openDict !== closeDict) {
    errors.push(`Unbalanced <dict> tags in ${rel} (${openDict} open vs ${closeDict} close)`);
  }
}

// Check Keyboard Info.plist required NSExtension keys
const kbPlistPath = path.join(iosDir, "TransKeyKeyboard/Info.plist");
if (fs.existsSync(kbPlistPath)) {
  const kbPlist = fs.readFileSync(kbPlistPath, "utf8");
  for (const requiredKey of [
    "com.apple.keyboard-service",
    "RequestsOpenAccess",
    "PrimaryLanguage",
    "KeyboardViewController",
    "TransKeyAppGroup",
  ]) {
    if (!kbPlist.includes(requiredKey)) {
      errors.push(`Keyboard Info.plist is missing required entry: ${requiredKey}`);
    }
  }
}

// Check App Group entitlement alignment
const appEnt = fs.readFileSync(path.join(iosDir, "TransKeyAI/TransKeyAI.entitlements"), "utf8");
const kbEnt = fs.readFileSync(path.join(iosDir, "TransKeyKeyboard/TransKeyKeyboard.entitlements"), "utf8");
if (appEnt.trim() !== kbEnt.trim()) {
  errors.push("App Group entitlements do not match between TransKeyAI and TransKeyKeyboard");
}

// 3. Check Swift files for balanced delimiters and forbidden UIKit imports in TransKeyCore
const swiftFiles = walkFiles(iosDir, ".swift");
if (swiftFiles.length === 0) {
  errors.push("No Swift source files found under ios/");
}

for (const filePath of swiftFiles) {
  const rel = path.relative(root, filePath);
  const src = fs.readFileSync(filePath, "utf8");

  // Ensure Shared (TransKeyCore) stays Foundation-only (extension-safe & cross-platform testable)
  if (rel.startsWith(path.join("ios", "Shared")) && /\bimport\s+(UIKit|SwiftUI)\b/.test(src)) {
    errors.push(`TransKeyCore file ${rel} must not import UIKit or SwiftUI`);
  }

  // Ensure Keyboard Extension never references UIApplication.shared (forbidden in App Extensions)
  if (rel.startsWith(path.join("ios", "TransKeyKeyboard")) && /\bUIApplication\.shared\b/.test(src)) {
    errors.push(`Keyboard Extension file ${rel} must not reference UIApplication.shared`);
  }

  // Ensure no hardcoded secrets in iOS sources
  if (/AIza[0-9A-Za-z_-]{20,}|sk-[0-9A-Za-z]{20,}/.test(src)) {
    errors.push(`Potential hardcoded API key detected in ${rel}`);
  }

  // Lex Swift source cleanly to verify balanced delimiters outside comments and string literals
  const stack = [];
  const matchOpen = { "}": "{", ")": "(", "]": "[" };
  let i = 0;
  let line = 1;
  let blockCommentDepth = 0;
  let inLineComment = false;
  let inString = false;
  let inMultilineString = false;
  let interpDepthStack = [];

  while (i < src.length) {
    const ch = src[i];
    const next = src[i + 1];
    const next2 = src[i + 2];

    if (ch === "\n") {
      line += 1;
      inLineComment = false;
      i += 1;
      continue;
    }

    if (inLineComment) {
      i += 1;
      continue;
    }

    if (blockCommentDepth > 0) {
      if (ch === "/" && next === "*") {
        blockCommentDepth += 1;
        i += 2;
      } else if (ch === "*" && next === "/") {
        blockCommentDepth -= 1;
        i += 2;
      } else {
        i += 1;
      }
      continue;
    }

    if (inMultilineString) {
      if (ch === "\\" && next === "(") {
        interpDepthStack.push({ type: "multiline", parenDepth: 1 });
        inMultilineString = false;
        i += 2;
      } else if (ch === "\\") {
        i += 2;
      } else if (ch === '"' && next === '"' && next2 === '"') {
        inMultilineString = false;
        i += 3;
      } else {
        i += 1;
      }
      continue;
    }

    if (inString) {
      if (ch === "\\" && next === "(") {
        interpDepthStack.push({ type: "single", parenDepth: 1 });
        inString = false;
        i += 2;
      } else if (ch === "\\") {
        i += 2;
      } else if (ch === '"') {
        inString = false;
        i += 1;
      } else {
        i += 1;
      }
      continue;
    }

    // Outside strings/comments
    if (ch === "/" && next === "/") {
      inLineComment = true;
      i += 2;
      continue;
    }
    if (ch === "/" && next === "*") {
      blockCommentDepth = 1;
      i += 2;
      continue;
    }
    if (ch === '"' && next === '"' && next2 === '"') {
      inMultilineString = true;
      i += 3;
      continue;
    }
    if (ch === '"') {
      inString = true;
      i += 1;
      continue;
    }

    if (interpDepthStack.length > 0) {
      const top = interpDepthStack[interpDepthStack.length - 1];
      if (ch === "(") {
        top.parenDepth += 1;
        i += 1;
        continue;
      }
      if (ch === ")") {
        top.parenDepth -= 1;
        if (top.parenDepth === 0) {
          interpDepthStack.pop();
          if (top.type === "multiline") inMultilineString = true;
          else inString = true;
        }
        i += 1;
        continue;
      }
    }

    if (ch === "{" || ch === "(" || ch === "[") {
      stack.push({ ch, line });
    } else if (ch === "}" || ch === ")" || ch === "]") {
      const expected = matchOpen[ch];
      const top = stack.pop();
      if (!top || top.ch !== expected) {
        errors.push(`Mismatched '${ch}' at ${rel}:${line}`);
        break;
      }
    }
    i += 1;
  }

  if (stack.length > 0) {
    const unclosed = stack[stack.length - 1];
    errors.push(`Unclosed '${unclosed.ch}' opened at ${rel}:${unclosed.line}`);
  }
  if (inString || inMultilineString || blockCommentDepth > 0) {
    errors.push(`Unterminated string or block comment in ${rel}`);
  }
}

// 4. Verify XcodeGen project.yml required targets & extension embedding
const projectYmlPath = path.join(iosDir, "project.yml");
if (fs.existsSync(projectYmlPath)) {
  const yml = fs.readFileSync(projectYmlPath, "utf8");
  for (const requiredToken of [
    "TransKeyCore:",
    "TransKeyAI:",
    "TransKeyKeyboard:",
    "TransKeyCoreTests:",
    "type: app-extension",
    "embed: true",
    "APPLICATION_EXTENSION_API_ONLY: YES",
    "INFOPLIST_FILE: TransKeyAI/Info.plist",
    "CODE_SIGN_ENTITLEMENTS: TransKeyAI/TransKeyAI.entitlements",
    "INFOPLIST_FILE: TransKeyKeyboard/Info.plist",
    "CODE_SIGN_ENTITLEMENTS: TransKeyKeyboard/TransKeyKeyboard.entitlements",
  ]) {
    if (!yml.includes(requiredToken)) {
      errors.push(`ios/project.yml is missing required configuration: ${requiredToken}`);
    }
  }
  if (/^\s+(info|entitlements):\s*$/m.test(yml)) {
    errors.push(
      "ios/project.yml must reference existing plists/entitlements via INFOPLIST_FILE and CODE_SIGN_ENTITLEMENTS (not target info:/entitlements: blocks that overwrite files on xcodegen generate)"
    );
  }
}

// 5. Verify Assets JSON files
for (const jsonFile of walkFiles(path.join(iosDir, "TransKeyAI/Resources"), ".json")) {
  try {
    JSON.parse(fs.readFileSync(jsonFile, "utf8"));
  } catch (err) {
    errors.push(`Invalid JSON in ${path.relative(root, jsonFile)}: ${err.message}`);
  }
}

console.log(`Scanned ${swiftFiles.length} Swift files and ${plistFiles.length} plist/entitlements files.`);
if (warnings.length > 0) {
  console.warn("Warnings:\n" + warnings.map((w) => `  - ${w}`).join("\n"));
}
if (errors.length > 0) {
  console.error("Validation FAILED:\n" + errors.map((e) => `  - ${e}`).join("\n"));
  process.exit(1);
}

console.log("iOS project structure validation PASSED (structural check only; compile on macOS via XcodeGen + xcodebuild).");
