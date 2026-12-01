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
