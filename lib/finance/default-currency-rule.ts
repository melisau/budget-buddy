import type { Currency } from "@/types/finance";

/**
 * The currency a summary starts with: the user's main currency. Someone whose
 * accounts are all in other currencies sees the oldest account's instead of an
 * empty page. `accounts` are the active ones, oldest first.
 */
export function pickDefaultCurrency(main: Currency, accounts: readonly { currency: Currency }[]): Currency {
  return accounts.length === 0 || accounts.some((account) => account.currency === main) ? main : accounts[0].currency;
}
