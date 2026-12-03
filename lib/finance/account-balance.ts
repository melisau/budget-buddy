export type BalanceRow = { account_id: string | null; type: string; amount: number | string; transaction_date: string };

/** Like a bank: a future-dated entry changes the balance on its date. */
export function accountBalance(accountId: string, initialBalance: number, rows: BalanceRow[], today: string) {
  return rows
    .filter((row) => row.account_id === accountId && row.transaction_date <= today)
    .reduce((sum, row) => sum + (row.type === "income" ? Number(row.amount) : -Number(row.amount)), initialBalance);
}

/** The last day the overview counts: the month's end, or today in the current month. */
export function countedUntil(monthEnd: string, today: string) {
  return monthEnd < today ? monthEnd : today;
}
