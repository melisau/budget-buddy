/** What the database's numeric(14, 2) can hold. */
export const MAX_MONEY = 999_999_999_999.99;

/** A number in cents that the database can store, or NaN. */
export function toMoney(value: unknown): number {
  const amount = Math.round(Number(value) * 100) / 100;
  return Math.abs(amount) <= MAX_MONEY ? amount : Number.NaN;
}

/** False for dates that do not exist, such as 2026-02-31. */
export function isRealDate(value: string): boolean {
  if (!/^\d{4}-\d{2}-\d{2}$/.test(value)) return false;
  const date = new Date(`${value}T00:00:00Z`);
  return !Number.isNaN(date.getTime()) && date.toISOString().slice(0, 10) === value;
}

/**
 * Reads an amount a person typed: 1250, 1.250, 1.250,50, 1250,5, 1,250.50, -20.
 * A single dot or comma followed by exactly three digits separates thousands.
 * Returns NaN for anything unclear, such as more than two decimals, so an
 * amount is refused instead of being stored a thousand times too small.
 * The mobile app has the same rules in `parseAmount` (core/theme.dart).
 */
export function parseAmountInput(input: string): number {
  const text = input.replace(/[\s₺$€£]/g, "");
  const match = /^(-?)(\d[\d.,]*|[.,]\d{1,2})$/.exec(text);
  if (!match) return Number.NaN;
  const body = match[2];
  const last = Math.max(body.lastIndexOf("."), body.lastIndexOf(","));
  if (last === -1) return Number(text);
  const separator = body[last];
  const other = separator === "." ? "," : ".";
  const grouped = (value: string, mark: string) => new RegExp(`^[1-9]\\d{0,2}(\\${mark}\\d{3})+$`).test(value);
  if (!body.includes(other) && grouped(body, separator)) return Number(match[1] + body.replaceAll(separator, ""));
  const whole = body.slice(0, last);
  const decimals = body.slice(last + 1);
  if (!/^\d{1,2}$/.test(decimals)) return Number.NaN;
  if (whole !== "" && !/^\d+$/.test(whole) && !grouped(whole, other)) return Number.NaN;
  return Number(`${match[1]}${whole.replaceAll(other, "") || "0"}.${decimals}`);
}
