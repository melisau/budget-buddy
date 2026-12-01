export type Currency = "TRY" | "EUR" | "USD" | "GBP";

export type TransactionType = "income" | "expense";

export type BudgetStatus = "safe" | "approaching" | "critical" | "exceeded";

export interface FinanceTransaction {
  id: string;
  title: string;
  category: string;
  accountName: string;
  transactionDate: string;
  amount: number;
  type: TransactionType;
}

export interface TransactionOption {
  id: string;
  name: string;
  type?: TransactionType;
  /** Accounts only. */
  currency?: Currency;
}

export interface StoredTransaction extends FinanceTransaction {
  categoryId: string;
  accountId: string;
  /** The currency of the account. */
  currency?: Currency;
  note: string | null;
  familyGroupId: string | null;
  ownerUserId?: string | null;
  createdByUserId?: string | null;
  hasReceipt?: boolean;
  /** One side of a transfer between own accounts. */
  isTransfer?: boolean;
}

export interface BudgetSummary {
  category: string;
  spent: number;
  limit: number;
}

export interface FamilyReceiptDraft {
  name: string;
  previewUrl: string;
  size: number;
}
