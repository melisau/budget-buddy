import assert from "node:assert/strict";
import test from "node:test";
import { budgetPace, shiftMonth } from "../lib/finance/budget-pace.ts";

test("what is left is spread over the remaining days, today included", () => {
  const pace = budgetPace(3000, 1500, "2026-11", "2026-11-16");
  assert.equal(pace.daysLeft, 15);
  assert.equal(pace.perDay, 100);
  assert.equal(pace.ahead, false);
});

test("spending well ahead of the calendar is flagged", () => {
  assert.equal(budgetPace(3000, 2400, "2026-11", "2026-11-15").ahead, true);
  assert.equal(budgetPace(3000, 3200, "2026-11", "2026-11-15").ahead, false);
});

test("past and future months", () => {
  assert.deepEqual(budgetPace(100, 40, "2026-10", "2026-11-15"), { elapsed: 1, daysLeft: 0, perDay: null, ahead: false });
  assert.deepEqual(budgetPace(310, 0, "2026-12", "2026-11-15"), { elapsed: 0, daysLeft: 31, perDay: 10, ahead: false });
  assert.equal(budgetPace(100, 130, "2026-11", "2026-11-15").perDay, null);
});

test("months shift over the year end", () => {
  assert.equal(shiftMonth("2026-01", -1), "2025-12");
  assert.equal(shiftMonth("2026-12", 1), "2027-01");
});
