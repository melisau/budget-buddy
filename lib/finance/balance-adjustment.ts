// "Bakiyeyi düzelt": the person types what is really left in an account and the
// difference to the app's balance is recorded as a plain expense (fees, tax,
// transfer cuts) or income, so the balance matches reality and reports show it.

/** Saved in English, like transfer titles; shown in the reader's language. */
export const BALANCE_ADJUSTMENT_TITLE = "Balance adjustment";
export const ADJUSTMENT_CATEGORIES = { expense: "Other expenses", income: "Other income" } as const;

export type BalanceAdjustment = { type: "expense" | "income"; amount: number };

/** The entry that turns `current` into `actual`, or null when they already match. */
export function balanceAdjustment(current: number, actual: number): BalanceAdjustment | null {
  const cents = Math.round(actual * 100) - Math.round(current * 100);
  if (cents === 0) return null;
  return { type: cents < 0 ? "expense" : "income", amount: Math.abs(cents) / 100 };
}

/** True when two balances differ by less than a cent. */
export function sameBalance(a: number, b: number) {
  return Math.round(a * 100) === Math.round(b * 100);
}
