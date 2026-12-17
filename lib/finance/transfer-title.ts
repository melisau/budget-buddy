import type { Language } from "@/lib/i18n/localized";

// Transfers and balance adjustments are saved with English titles ("Transfer
// to Cash"); show them in the reader's language. Any other title is shown as
// the user wrote it.
export function transferTitle(title: string, language: Language): string {
  if (title === "Balance adjustment") return language === "tr" ? "Bakiye düzeltme" : language === "de" ? "Saldokorrektur" : title;
  const match = /^Transfer (to|from) (.+)$/.exec(title);
  if (!match || language === "en") return title;
  const [, direction, account] = match;
  if (language === "tr") return direction === "to" ? `${account} hesabına transfer` : `${account} hesabından transfer`;
  return direction === "to" ? `Übertrag an ${account}` : `Übertrag von ${account}`;
}
