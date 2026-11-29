import assert from "node:assert/strict";
import test from "node:test";
import { daysLeft, monthlyNeeded, sortGoals, summarizeGoals } from "../lib/finance/goal-math.ts";

const today = "2026-11-29";
const goal = (target_amount: number, current_amount: number, deadline: string | null) => ({ target_amount, current_amount, deadline });

test("the monthly amount spreads what is left over the months to the deadline", () => {
  assert.equal(monthlyNeeded(goal(50000, 0, "2027-01-01"), today), 25000);
  assert.equal(Math.round(monthlyNeeded(goal(50000, 0, "2027-02-25"), today)!), 16667);
  assert.equal(monthlyNeeded(goal(500, 100, today), today), 400);
});

test("no monthly amount without a deadline, after it, or when completed", () => {
  assert.equal(monthlyNeeded(goal(100, 0, null), today), null);
  assert.equal(monthlyNeeded(goal(100, 0, "2026-11-28"), today), null);
  assert.equal(monthlyNeeded(goal(100, 120, "2027-01-01"), today), null);
});

test("days left", () => {
  assert.equal(daysLeft("2027-01-01", today), 33);
  assert.equal(daysLeft("2026-11-28", today), -1);
  assert.equal(daysLeft(null, today), null);
});

test("nearest deadline first, then undated, completed last", () => {
  const done = goal(10, 10, "2026-12-01"), undated = goal(10, 0, null), far = goal(10, 0, "2027-02-25"), near = goal(10, 0, "2027-01-01");
  assert.deepEqual(sortGoals([done, undated, far, near]), [near, far, undated, done]);
});

test("totals never count an overshoot as negative", () => {
  assert.deepEqual(summarizeGoals([goal(100, 150, null), goal(300, 100, "2026-12-10")], today), { saved: 250, remaining: 200, monthly: 200 });
});
