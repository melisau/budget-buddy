import assert from "node:assert/strict";
import test from "node:test";
import { parseTransactionCsv, skippedRows } from "../lib/finance/csv-import.ts";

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

test("bad rows are listed once each, with the row number a spreadsheet shows, and the rest is read", () => {
  const { transactions, issues } = parseTransactionCsv([
    "date,description,amount,type",
    "2026-12-01,Coffee,5,expense",
    "",
    "2026-02-31,,5,expense",
    "2026-12-02,Lunch,0.001,expense",
    `2026-12-02,${"x".repeat(161)},5,expense`,
    "2026-12-03,Salary,100,income",
  ].join("\n"));
  assert.deepEqual(transactions.map((row) => [row.rowNumber, row.title]), [[2, "Coffee"], [7, "Salary"]]);
  const skipped = skippedRows(issues);
  assert.deepEqual(skipped.map((row) => row.rowNumber), [4, 5, 6]);
  assert.equal(skipped[0].messages.length, 2);
  assert.match(skipped[1].messages[0], /non-zero amount/);
  assert.match(skipped[2].messages[0], /too long/);
});

test("an empty file has nothing to read", () => {
  assert.deepEqual(parseTransactionCsv(""), { transactions: [], issues: [], delimiter: "," });
});

test("three digits after a separator are thousands, except after a lone zero", () => {
  const amounts = parseTransactionCsv("date;description;amount;type\n2026-12-01;A;1.250;expense\n2026-12-01;B;0,500;expense\n2026-12-01;C;-0.250;").transactions.map((row) => row.amount);
  assert.deepEqual(amounts, [1250, 0.5, 0.25]);
});
