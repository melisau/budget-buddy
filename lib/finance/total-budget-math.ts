// Pure helpers for the overall monthly budget (no database), easy to test.

export function monthBounds(month: string): { start: string; end: string } | null {
  if (!/^\d{4}-(0[1-9]|1[0-2])$/.test(month)) return null;
  const [year, number] = month.split("-").map(Number);
  return { start: `${month}-01`, end: new Date(Date.UTC(year, number, 0)).toISOString().slice(0, 10) };
}

type AccountCurrency = { currency: string };
export type BudgetRow = { transfer_group_id: string | null; account?: AccountCurrency | AccountCurrency[] | null };

/**
 * Budgets are in the user's main currency. Transfers between own accounts and
 * amounts in other currencies do not count; nothing is converted.
 */
export function countsForBudget(row: BudgetRow, currency: string): boolean {
  const account = Array.isArray(row.account) ? row.account[0] : row.account;
  return !row.transfer_group_id && (!account || account.currency === currency);
}

/** Spending and income totals for one month. */
export function monthTotals(rows: (BudgetRow & { type: string; amount: number | string })[], currency: string) {
  return rows.reduce((totals, row) => {
    if (!countsForBudget(row, currency)) return totals;
    if (row.type === "expense") totals.spent += Number(row.amount);
    else if (row.type === "income") totals.income += Number(row.amount);
    return totals;
  }, { spent: 0, income: 0 });
}
