// How a monthly budget is going. No imports, so it can be unit-tested directly.

export type BudgetPace = {
  /** Share of the month that has passed, 0–1 (1 for past months, 0 for future ones). */
  elapsed: number;
  /** Days left including today; 0 when the month is over. */
  daysLeft: number;
  /** What can still be spent per remaining day; null when the month is over or the budget is used up. */
  perDay: number | null;
  /** Spending runs ahead of the calendar by more than ten points. */
  ahead: boolean;
};

export function budgetPace(limit: number, spent: number, month: string, today: string): BudgetPace {
  const [year, number] = month.split("-").map(Number);
  const days = new Date(Date.UTC(year, number, 0)).getUTCDate();
  const current = today.slice(0, 7);
  const day = current === month ? Number(today.slice(8, 10)) : current > month ? days : 0;
  const daysLeft = current === month ? days - day + 1 : current > month ? 0 : days;
  const elapsed = day / days;
  const remaining = limit - spent;
  return {
    elapsed, daysLeft,
    perDay: daysLeft > 0 && remaining > 0 ? remaining / daysLeft : null,
    ahead: current === month && limit > 0 && spent < limit && spent / limit > elapsed + 0.1,
  };
}

export function shiftMonth(month: string, by: number): string {
  const [year, number] = month.split("-").map(Number);
  return new Date(Date.UTC(year, number - 1 + by, 1)).toISOString().slice(0, 7);
}
