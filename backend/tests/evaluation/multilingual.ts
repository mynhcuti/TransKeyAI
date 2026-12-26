import { SUPPORTED_TARGET_LANGUAGES } from "../../src/modules/translation/translation.schema.js";
import type { TargetLanguage } from "../../src/modules/translation/translation.types.js";
import type { TranslationEvalCase } from "./vi-zh-dataset.js";

// Script checks are smoke tests. A separate greeting anchor distinguishes Latin targets.
const profiles: Record<TargetLanguage, [string, RegExp, string, RegExp]> = {
  "zh-CN": ["Chinese", /\p{Script=Han}/u, "你好", /你好|您好|嗨|哈喽/],
  "zh-TW": ["Chinese", /\p{Script=Han}/u, "你好", /你好|您好|嗨|哈囉/],
  en: ["English", /[a-z]/i, "Hello", /\b(hello|hi|hey|greetings)\b/i],
  ja: ["Japanese", /[\p{Script=Hiragana}\p{Script=Katakana}\p{Script=Han}]/u, "こんにちは", /こんにちは|やあ|どうも|ハロー/],
  ko: ["Korean", /\p{Script=Hangul}/u, "안녕하세요", /안녕/],
  th: ["Thai", /\p{Script=Thai}/u, "สวัสดี", /สวัสดี|หวัดดี/],
  id: ["Indonesian", /[a-z]/i, "Halo", /\b(halo|hai|salam)\b/i],
  fr: ["French", /[a-z]/i, "Bonjour", /\b(bonjour|salut|coucou|bonsoir)\b/i],
  de: ["German", /[a-z]/i, "Hallo", /\b(hallo|guten tag|servus|moin)\b/i],
  es: ["Spanish", /[a-z]/i, "Hola", /\b(hola|buenas)\b/i],
  pt: ["Portuguese", /[a-z]/i, "Olá", /olá|\boi\b|bom dia/iu],
  ru: ["Russian", /\p{Script=Cyrillic}/u, "Привет", /привет|здравств|добрый день/iu],
};

type Sample = [string, TranslationEvalCase["category"], TranslationEvalCase["tone"], string, ...string[]];
const samples: Sample[] = [
  ["hello", "conversational", "natural", "Xin chào!"],
  ["thanks", "conversational", "polite", "Cảm ơn bạn đã giúp mình."],
  ["later", "short_chat", "casual", "Hẹn gặp lại nhé!"],
  ["wait", "short_chat", "natural", "Đợi mình 2 phút.", "2"],
  ["ready", "qa", "casual", "Sẵn sàng chưa?"],
  ["team", "qa", "polite", "Bạn có muốn lập đội cùng tôi không?"],
  ["dragon", "gaming", "gaming", "Tập trung ăn rồng!"],
  ["ult", "gaming", "gaming", "Đợi mình hồi chiêu cuối rồi mở giao tranh."],
  ["retreat", "gaming", "gaming", "Rút lui về thủ nhà!"],
  ["gank", "gaming", "gaming", "Cẩn thận, rừng địch đang xuống."],
  ["mid", "gaming", "gaming", "Mất dấu đường giữa rồi!"],
  ["push", "gaming", "gaming", "Đừng đẩy trụ một mình."],
  ["nodia", "slang", "casual", "minh sap den roi"],
  ["short", "slang", "casual", "đợi mình tí nha mn"],
  ["sorry", "casual", "casual", "Xin lỗi nha, mình đến trễ."],
  ["emoji", "emoji", "casual", "Hay quá 😄", "😄"],
  ["flag", "emoji", "natural", "Cố lên nhé 💪", "💪"],
  ["user", "names_usernames", "gaming", "@Luna_47 về ngay!", "@Luna_47"],
  ["id", "names_usernames", "polite", "Vui lòng gửi mã TK-2048.", "TK-2048"],
  ["link", "punctuation_special", "natural", "Xem ở https://example.org/a", "https://example.org/a"],
  ["lines", "punctuation_special", "natural", "Đừng lo!\nMình đang đến."],
  ["time", "punctuation_special", "polite", "Hẹn bạn lúc 18:30.", "18:30"],
  ["long", "long_sentence", "polite", "Nếu bạn không bận thì sau khi xong trận này chúng ta cùng luyện tập thêm nhé."],
  ["plan", "long_sentence", "gaming", "Nếu đối phương đi hết lên trên thì chúng ta xuống dưới đẩy trụ rồi về phòng thủ."],
];

export const multilingualCases = SUPPORTED_TARGET_LANGUAGES.flatMap(targetLanguage => {
  const [languageName, , greeting] = profiles[targetLanguage];
  return samples.map(([id, category, tone, vietnamese, ...mustPreserveTokens]) => ({
    id: targetLanguage + "-" + id, category, tone, vietnamese, targetLanguage, languageName, greeting,
    mustPreserveTokens, expectedBehavior: "Preserve intent and tokens in " + languageName,
  } satisfies TranslationEvalCase & { languageName: string; greeting: string }));
});

export function matchesTarget(c: TranslationEvalCase, output: string): boolean {
  const [, script, , greeting] = profiles[c.targetLanguage];
  const text = (c.mustPreserveTokens ?? []).reduce((s, t) => s.replaceAll(t, ""), output);
  return script.test(text) && (!c.id.endsWith("-hello") || greeting.test(text));
}
