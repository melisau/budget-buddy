import { localized, localeOf, type Language } from "@/lib/i18n/localized";

/**
 * The heading above a day's transactions on phones: "Bugün", "Dün", "12 Aralık",
 * with the year for other years. Same as dayHeading in the mobile app's transactions.dart.
 */
export function dayHeading(date: string, today: string, language: Language): string {
  const days = (Date.parse(today) - Date.parse(date)) / 86_400_000;
  if (days === 0) return localized("Today", language);
  if (days === 1) return localized("Yesterday", language);
  return new Intl.DateTimeFormat(localeOf(language), {
    day: "numeric", month: "long", timeZone: "UTC",
    ...(date.slice(0, 4) === today.slice(0, 4) ? {} : { year: "numeric" }),
  }).format(new Date(`${date}T00:00:00Z`));
}
