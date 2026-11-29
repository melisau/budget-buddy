import assert from "node:assert/strict";
import test from "node:test";
import { analyticsOverview, type OverviewItem } from "../lib/finance/analytics-overview.ts";

let id = 0;
const item = (type: "income" | "expense", amount: number, transaction_date: string, category = "Groceries"): OverviewItem => ({ id: String(++id), title: category, type, amount, transaction_date, category });

const items = [
  item("income", 1000, "2026-11-01", "Salary"), item("expense", 300, "2026-11-02"), item("expense", 100, "2026-11-10", "Dining"), item("expense", 50, "2026-11-28", "Dining"),
  item("income", 800, "2026-10-01", "Salary"), item("expense", 200, "2026-10-05"), item("expense", 500, "2026-10-25", "Travel"),
];

test("a running month is compared with the same days of the month before", () => {
  const o = analyticsOverview(items, "2026-11", 1, "2026-11-10");
  assert.equal(o.running, true);
  assert.deepEqual(o.toDate, { income: 1000, expense: 400 });
  assert.deepEqual(o.previous, { income: 800, expense: 200 });
  assert.equal(o.expense, 450);
  assert.equal(o.days, 10);
  assert.equal(o.dailyExpense, 40);
});

test("a finished month is compared with the whole month before", () => {
  const o = analyticsOverview(items, "2026-11", 1, "2026-12-15");
  assert.equal(o.running, false);
  assert.equal(o.previous.expense, 700);
  assert.equal(o.days, 30);
  assert.equal(o.savingsRate, 0.55);
});

test("the last day of a longer month does not run into the next one", () => {
  const o = analyticsOverview([item("expense", 10, "2026-02-28"), item("expense", 99, "2026-03-01")], "2026-03", 1, "2026-03-30");
  assert.equal(o.previous.expense, 10);
});

test("categories are sorted with shares and the earlier amount", () => {
  const o = analyticsOverview(items, "2026-11", 1, "2026-12-15");
  assert.deepEqual(o.categories.map((c) => [c.name, c.amount, c.previous, c.count]), [["Groceries", 300, 200, 1], ["Dining", 150, 0, 2]]);
  assert.equal(Math.round(o.categories.reduce((sum, c) => sum + c.share, 0) * 100), 100);
});

test("the pace line stops at today and the earlier one runs on", () => {
  const o = analyticsOverview(items, "2026-11", 1, "2026-11-10");
  assert.equal(o.pace[9].current, 400);
  assert.equal(o.pace[10].current, null);
  assert.equal(o.pace[29].previous, 700);
  assert.equal(o.pace.length, 31);
});

test("weekday averages divide by how often the day occurred", () => {
  const o = analyticsOverview(items, "2026-11", 1, "2026-12-15");
  // 2 November 2026 is a Monday; November 2026 has five Mondays.
  assert.deepEqual(o.weekdays[0], { total: 300, average: 60 });
});

test("an empty or future period is all zeros", () => {
  const o = analyticsOverview([], "2027-05", 3, "2026-11-10");
  assert.equal(o.savingsRate, null);
  assert.equal(o.dailyExpense, 0);
  assert.equal(o.highest, null);
  assert.ok(o.pace.every((p) => p.current === null));
});
