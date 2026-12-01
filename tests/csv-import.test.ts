import assert from "node:assert/strict";
import test from "node:test";
import { parseTransactionCsv } from "../lib/finance/csv-import.ts";

test("Turkish headers are recognised, also with dotless i", () => {
  const { transactions, issues } = parseTransactionCsv("Tarih;Açıklama;Tutar;Tür;Hesap Adı;Para Birimi\n01.12.2026;Market;1.250,50;Gider;Nakit;TL");
  assert.deepEqual(issues, []);
  assert.deepEqual(transactions.map(({ title, amount, type, accountName, currency, transactionDate }) => [title, amount, type, accountName, currency, transactionDate]), [["Market", 1250.5, "expense", "Nakit", "TRY", "2026-12-01"]]);
});

test("the sign decides only when the file uses signs; otherwise nothing is guessed", () => {
  const signed = parseTransactionCsv("date,description,amount\n2026-12-01,Coffee,-5\n2026-12-01,Salary,100");
  assert.deepEqual(signed.transactions.map((row) => [row.type, row.amount, row.currency]), [["expense", 5, ""], ["income", 100, ""]]);
  const unsigned = parseTransactionCsv("date,description,amount\n2026-12-01,Coffee,5");
  assert.equal(unsigned.transactions.length, 0);
  assert.match(unsigned.issues[0].message, /type column/);
});

test("equal rows are all read", () => {
  assert.equal(parseTransactionCsv("date,description,amount,type\n2026-12-01,Coffee,5,expense\n2026-12-01,Coffee,5,expense").transactions.length, 2);
});
