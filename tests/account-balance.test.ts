import assert from "node:assert/strict";
import test from "node:test";
import { accountBalance, countedUntil } from "../lib/finance/account-balance.ts";

const rows = [
  { account_id: "a", type: "income", amount: "1000.50", transaction_date: "2026-12-01" },
  { account_id: "a", type: "expense", amount: 200, transaction_date: "2026-12-03" },
  { account_id: "a", type: "expense", amount: 500, transaction_date: "2026-12-28" },
  { account_id: "b", type: "expense", amount: 99, transaction_date: "2026-12-01" },
];

test("a future-dated entry changes the balance only on its date", () => {
  assert.equal(accountBalance("a", 100, rows, "2026-12-03"), 900.5);
  assert.equal(accountBalance("a", 100, rows, "2026-12-28"), 400.5);
});

test("the overview counts up to today in the current month", () => {
  assert.equal(countedUntil("2026-12-31", "2026-12-03"), "2026-12-03");
  assert.equal(countedUntil("2026-11-30", "2026-12-03"), "2026-11-30");
});
