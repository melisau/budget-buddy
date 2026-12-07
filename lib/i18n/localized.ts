import { de } from "./de.ts";
import { tr } from "./tr.ts";

export type Language = "en" | "tr" | "de";
export const LANGUAGES: readonly Language[] = ["en", "tr", "de"];

export function isLanguage(value: unknown): value is Language {
  return value === "en" || value === "tr" || value === "de";
}

// The language the UI is rendering in. LanguageProvider sets it on every render,
// before its children, so helpers below can be called without a hook.
let current: Language = "en";
export function setCurrentLanguage(language: Language) { current = language; }
export function currentLanguage(): Language { return current; }

const tables: Record<Language, Record<string, string> | null> = { en: null, tr, de };

/** An English UI text in the reader's language, from lib/i18n/tr.ts or lib/i18n/de.ts. */
export function localized(english: string, language: Language = current): string {
  return tables[language]?.[english] ?? english;
}

/** Fills `{name}` placeholders in a translated text: fill(t("Week {value}"), { value: 3 }). */
export function fill(text: string, values: Record<string, string | number>): string {
  return text.replace(/\{(\w+)\}/g, (match, name: string) => (name in values ? String(values[name]) : match));
}

/** Intl locale for numbers and dates. */
export function localeOf(language: Language): string {
  return language === "tr" ? "tr-TR" : language === "de" ? "de-DE" : "en-US";
}

/** For texts with values inside: the German version when the reader uses German, else the English one. */
export function germanOr(german: string, english: string, language: Language = current): string {
  return language === "de" ? german : english;
}
