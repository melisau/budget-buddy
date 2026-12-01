import assert from "node:assert/strict";
import { readFile } from "node:fs/promises";
import test from "node:test";
import { isRealDate, toMoney } from "../lib/finance/amount.ts";
import { apiErrorText } from "../lib/i18n/api-errors.ts";
import { todayInIstanbul } from "../lib/notifications/rules.ts";
import { transactionRequestSchema } from "../validations/transaction.ts";

const base = { type: "expense", amount: 10, title: "Market", category: "6f1c2a3b-1d2e-4f5a-8b9c-0d1e2f3a4b5c", date: "2026-12-01" };

test("amounts the database cannot store are refused before it is asked", () => {
  assert.equal(toMoney(12.345), 12.35);
  assert.ok(Number.isNaN(toMoney(1e13)));
  assert.ok(Number.isNaN(toMoney("x")));
  assert.equal(transactionRequestSchema.parse({ ...base, amount: "933.80" }).amount, 933.8);
  for (const amount of [0.001, 1e13, 0, -5, "x"]) assert.equal(transactionRequestSchema.safeParse({ ...base, amount }).success, false, String(amount));
});

test("dates must exist", () => {
  assert.equal(isRealDate("2028-02-29"), true);
  for (const date of ["2026-02-31", "2026-13-01", "2026-2-1", ""]) assert.equal(isRealDate(date), false, date);
  assert.equal(transactionRequestSchema.safeParse({ ...base, date: "2026-02-31" }).success, false);
});

test("just after midnight in Turkey it is already the new day", () => {
  assert.equal(todayInIstanbul(new Date("2026-11-30T22:30:00Z")), "2026-12-01");
});

test("API errors follow the reader's language", () => {
  assert.equal(apiErrorText("Budget not found.", "tr"), "Bütçe bulunamadı.");
  assert.equal(apiErrorText("Budget not found.", "de"), "Budget nicht gefunden.");
  assert.equal(apiErrorText("Budget not found.", "en"), "Budget not found.");
  assert.equal(apiErrorText("Unable to load analytics.", "tr"), "İşlem tamamlanamadı. Biraz sonra tekrar dene.");
  assert.equal(apiErrorText("Hesaplar yüklenemedi.", "tr"), "Hesaplar yüklenemedi.");
  assert.equal(apiErrorText("constructor", "tr"), "constructor");
});

test("every e-mail has a Turkish, English and German text with the same links", async () => {
  for (const name of ["confirmation", "recovery", "email_change"]) {
    const html = await readFile(new URL(`../supabase/templates/${name}.html`, import.meta.url), "utf8");
    const [, en, de, tr] = /\{\{ if eq \.Data\.language "en" \}\}([\s\S]*)\{\{ else if eq \.Data\.language "de" \}\}([\s\S]*)\{\{ else \}\}([\s\S]*)\{\{ end \}\}/.exec(html) ?? assert.fail(name);
    const links = (text: string) => text.match(/href="[^"]+"/g);
    assert.deepEqual(links(de), links(en));
    assert.deepEqual(links(tr), links(en));
  }
});
