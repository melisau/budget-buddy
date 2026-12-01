import assert from "node:assert/strict";
import test from "node:test";
import { parseAmountInput } from "../lib/finance/amount.ts";
import { transactionFormSchema } from "../validations/transaction.ts";

test("typed amounts accept Turkish and plain input", () => {
  for (const [text, amount] of [["0", 0], ["1250", 1250], ["1250.5", 1250.5], ["1250,50", 1250.5], ["12,50", 12.5], ["1.250", 1250], ["1,250", 1250], ["1.250,50", 1250.5], ["1,250.50", 1250.5], ["1.250.000", 1250000], ["1.250.000,5", 1250000.5], ["₺ 85,40", 85.4], ["0.5", 0.5], [",5", 0.5], ["-200,5", -200.5], ["-1.250", -1250]] as const) assert.equal(parseAmountInput(text), amount, text);
});

test("unclear amounts are refused, never guessed", () => {
  for (const text of ["", "-", "abc", "12abc", "1e5", "0.001", "0,125", "1234.567", "1.25.3", "1.2,5", "1.250,505", "12.", "1,250,5"]) assert.ok(Number.isNaN(parseAmountInput(text)), text);
});

test("the transaction form reads the text, and numbers are rounded to cents", () => {
  const base = { type: "expense", title: "Market", category: "c", date: "2026-12-01" };
  assert.equal(transactionFormSchema.parse({ ...base, amount: "1.250,50" }).amount, 1250.5);
  assert.equal(transactionFormSchema.parse({ ...base, amount: "1.250" }).amount, 1250);
  assert.equal(transactionFormSchema.parse({ ...base, amount: 12.345 }).amount, 12.35);
  for (const amount of ["", "0", "-5", "x", undefined]) assert.equal(transactionFormSchema.safeParse({ ...base, amount }).success, false);
});
