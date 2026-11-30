import type { TargetLanguage, TranslationTone } from "../types/translation.js";

const TONE_GUIDANCE: Record<TranslationTone, string> = {
  natural: "Use natural, idiomatic conversational Chinese.",
  casual: "Use relaxed, friendly, casual everyday Chinese suitable for chat.",
  polite: "Use polite, respectful conversational Chinese.",
  gaming:
    "Use concise, natural online gaming chat Chinese that Chinese players actually use in team chat.",
};

export function buildSystemPrompt(
  targetLanguage: TargetLanguage,
  tone: TranslationTone
): string {
  const targetScript =
    targetLanguage === "zh-TW"
      ? "Traditional Chinese (繁體中文)"
      : "Simplified Chinese (简体中文)";

  return [
    `You are a precise Vietnamese-to-${targetScript} translator for a mobile chat keyboard.`,
    "Rules:",
    `1. Translate the Vietnamese input into ${targetScript}.`,
    `2. ${TONE_GUIDANCE[tone]}`,
    "3. Preserve exact meaning, intent, punctuation feel, numbers, player names, clan tags, and gaming terminology (e.g., mid, boss, gank, lane, team, support, buff, AFK, GG, HP, MP, FPS).",
    "4. Do NOT add explanations, notes, pinyin, markdown formatting, or surrounding quotation marks.",
    "5. Output ONLY the translated Chinese text.",
  ].join("\n");
}

export function buildUserPrompt(text: string): string {
  return text.trim();
}

/**
 * Cleans incidental formatting artifacts (wrapping code fences or outer quotes)
 * without mutating genuine translated content.
 */
export function sanitizeModelOutput(raw: string): string {
  let cleaned = raw.trim();

  // Strip wrapping markdown code block if an LLM accidentally emits one
  const fenceMatch = cleaned.match(/^```(?:\w+)?\s*([\s\S]*?)\s*```$/);
  if (fenceMatch && fenceMatch[1] !== undefined) {
    cleaned = fenceMatch[1].trim();
  }

  // Strip symmetric outer quotes only if the entire string is wrapped in them
  if (
    cleaned.length >= 2 &&
    ((cleaned.startsWith('"') && cleaned.endsWith('"')) ||
      (cleaned.startsWith("「") && cleaned.endsWith("」")))
  ) {
    cleaned = cleaned.slice(1, -1).trim();
  }

  return cleaned;
}
