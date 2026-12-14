import assert from "node:assert/strict";
import { describe, test } from "node:test";
import { daysUntil, dueOccurrences, isSubscriptionItem, MAX_CATCH_UP, monthlyEquivalent, nextDateAfterEdit, nextOccurrenceAfter, occurrenceAt, occurrencesBetween, pastOccurrences, summarizeRecurring } from "../lib/finance/recurring.ts";

describe("occurrences", () => {
  test("monthly keeps the day, and clamps to short months without drifting", () => {
    assert.equal(occurrenceAt("2026-01-31", "monthly", 1), "2026-02-28");
    assert.equal(occurrenceAt("2026-01-31", "monthly", 2), "2026-03-31");
    assert.equal(occurrenceAt("2026-01-31", "monthly", 13), "2027-02-28");
    assert.equal(occurrenceAt("2026-11-15", "monthly", 2), "2027-01-15");
  });

  test("weekly adds seven days, across month and year ends", () => {
    assert.equal(occurrenceAt("2026-12-28", "weekly", 1), "2027-01-04");
    assert.equal(occurrenceAt("2026-11-02", "weekly", 0), "2026-11-02");
  });

  test("yearly keeps the date and handles 29 February", () => {
    assert.equal(occurrenceAt("2024-02-29", "yearly", 1), "2025-02-28");
    assert.equal(occurrenceAt("2024-02-29", "yearly", 4), "2028-02-29");
    assert.equal(occurrenceAt("2026-03-10", "yearly", 2), "2028-03-10");
  });

  test("every N weeks, months or years", () => {
    assert.equal(occurrenceAt("2026-08-31", "monthly", 1, 6), "2027-02-28");
    assert.equal(occurrenceAt("2026-08-31", "monthly", 2, 6), "2027-08-31");
    assert.equal(occurrenceAt("2026-12-01", "weekly", 2, 2), "2026-12-29");
    assert.equal(nextOccurrenceAfter("2026-01-15", "monthly", "2026-03-15", 6), "2026-07-15");
    const due = dueOccurrences({ startDate: "2026-01-15", frequency: "monthly", interval: 6, nextDate: "2026-01-15", endDate: null }, "2026-11-16");
    assert.deepEqual(due.dates, ["2026-01-15", "2026-07-15"]);
    assert.equal(due.nextDate, "2027-01-15");
    assert.equal(monthlyEquivalent(600, "monthly", 6), 100);
    assert.equal(monthlyEquivalent(2400, "yearly", 2), 100);
  });

  test("occurrencesBetween is inclusive on both ends", () => {
    assert.deepEqual(occurrencesBetween("2026-01-15", "monthly", "2026-02-15", "2026-04-15"), ["2026-02-15", "2026-03-15", "2026-04-15"]);
    assert.deepEqual(occurrencesBetween("2026-01-15", "monthly", "2026-02-16", "2026-03-14"), []);
  });

  test("the next occurrence is strictly after the given day", () => {
    assert.equal(nextOccurrenceAfter("2026-01-15", "monthly", "2026-03-15"), "2026-04-15");
    assert.equal(nextOccurrenceAfter("2026-01-15", "monthly", "2026-03-14"), "2026-03-15");
  });
});

describe("due occurrences", () => {
  const rent = { startDate: "2026-09-01", frequency: "monthly" as const, nextDate: "2026-09-01", endDate: null };

  test("creates every missed month up to today and moves the next date on", () => {
    const result = dueOccurrences(rent, "2026-11-16");
    assert.deepEqual(result.dates, ["2026-09-01", "2026-10-01", "2026-11-01"]);
    assert.equal(result.nextDate, "2026-12-01");
    assert.equal(result.finished, false);
  });

  test("nothing is due before the next date, and a second run is a no-op", () => {
    const first = dueOccurrences(rent, "2026-11-16");
    const second = dueOccurrences({ ...rent, nextDate: first.nextDate }, "2026-11-16");
    assert.deepEqual(second.dates, []);
    assert.equal(second.nextDate, "2026-12-01");
  });

  test("an item due today is created today", () => {
    assert.deepEqual(dueOccurrences({ ...rent, nextDate: "2026-11-01" }, "2026-11-01").dates, ["2026-11-01"]);
  });

  test("stops at the end date and reports the schedule as finished", () => {
    const result = dueOccurrences({ ...rent, endDate: "2026-10-15" }, "2026-11-16");
    assert.deepEqual(result.dates, ["2026-09-01", "2026-10-01"]);
    assert.equal(result.finished, true);
  });

  test("a long gap only creates the most recent occurrences", () => {
    const weekly = { startDate: "2020-01-06", frequency: "weekly" as const, nextDate: "2020-01-06", endDate: null };
    const result = dueOccurrences(weekly, "2026-11-16");
    assert.equal(result.dates.length, MAX_CATCH_UP);
    assert.ok(result.dates.every((date) => date <= "2026-11-16"));
    assert.ok(result.nextDate > "2026-11-16");
  });
});

describe("payments already made before today", () => {
  const monthly = { frequency: "monthly" as const, interval: 1, endDate: null };
  test("a subscription started yesterday has one past payment", () => {
    assert.deepEqual(pastOccurrences({ ...monthly, startDate: "2026-12-13" }, "2026-12-14"), ["2026-12-13"]);
  });
  test("today and later are not past", () => {
    assert.deepEqual(pastOccurrences({ ...monthly, startDate: "2026-12-14" }, "2026-12-14"), []);
    assert.deepEqual(pastOccurrences({ ...monthly, startDate: "2026-12-20" }, "2026-12-14"), []);
  });
  test("every payment since the start, up to the end date and the catch-up limit", () => {
    assert.deepEqual(pastOccurrences({ ...monthly, startDate: "2026-10-14" }, "2026-12-14"), ["2026-10-14", "2026-11-14"]);
    assert.deepEqual(pastOccurrences({ ...monthly, startDate: "2026-09-01", endDate: "2026-10-15" }, "2026-12-14"), ["2026-09-01", "2026-10-01"]);
    const many = pastOccurrences({ frequency: "weekly", interval: 1, endDate: null, startDate: "2020-01-01" }, "2026-12-14");
    assert.equal(many.length, MAX_CATCH_UP);
    assert.ok(many.at(-1)! < "2026-12-14");
  });
});

describe("subscription cost", () => {
  test("converts every frequency to a monthly cost", () => {
    assert.equal(monthlyEquivalent(100, "monthly"), 100);
    assert.equal(monthlyEquivalent(1200, "yearly"), 100);
    assert.equal(monthlyEquivalent(10, "weekly"), 43.33);
  });

  test("counts days until a renewal", () => {
    assert.equal(daysUntil("2026-11-20", "2026-11-16"), 4);
    assert.equal(daysUntil("2026-11-16", "2026-11-16"), 0);
    assert.equal(daysUntil("2026-11-10", "2026-11-16"), -6);
  });
});

describe("recurring overview", () => {
  test("an expense in the Subscriptions category counts as a subscription", () => {
    assert.equal(isSubscriptionItem({ kind: "regular", type: "expense", categoryName: "Subscriptions" }), true);
    assert.equal(isSubscriptionItem({ kind: "subscription", type: "expense", categoryName: "Entertainment" }), true);
    assert.equal(isSubscriptionItem({ kind: "regular", type: "expense", categoryName: "Housing" }), false);
    assert.equal(isSubscriptionItem({ kind: "regular", type: "income", categoryName: "Subscriptions" }), false);
  });

  test("totals skip paused items and the next payment is the earliest active expense", () => {
    const item = (type: "income" | "expense", monthlyAmount: number, nextDate: string, active = true) => ({ type, monthlyAmount, nextDate, active });
    const result = summarizeRecurring([
      item("expense", 1000, "2026-12-23"), item("expense", 16.67, "2027-11-23"),
      item("expense", 60, "2026-12-01", false), item("income", 45000, "2026-12-15"),
    ]);
    assert.equal(result.expense, 1016.67);
    assert.equal(result.income, 45000);
    assert.equal(result.expenseCount, 2);
    assert.equal(result.incomeCount, 1);
    assert.equal(result.next?.nextDate, "2026-12-23");
  });

  test("there is no next payment without an active expense", () => {
    assert.equal(summarizeRecurring([]).next, null);
  });
});

test("editing keeps the next date unless the schedule changed", () => {
  const before = { startDate: "2026-01-05", frequency: "monthly" as const, interval: 1, nextDate: "2027-01-05" };
  assert.equal(nextDateAfterEdit(before, { startDate: "2026-01-05", frequency: "monthly", interval: 1 }, "2026-12-05"), "2027-01-05");
  assert.equal(nextDateAfterEdit(before, { startDate: "2026-01-05", frequency: "monthly", interval: 2 }, "2026-12-05"), "2026-12-05");
  assert.equal(nextDateAfterEdit(before, { startDate: "2026-01-20", frequency: "monthly", interval: 1 }, "2026-12-20"), "2026-12-20");
});
