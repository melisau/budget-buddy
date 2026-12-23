import assert from "node:assert/strict";
import { test } from "node:test";
import { dayHeading } from "../lib/finance/day-heading.ts";

test("a day heading reads like a person would say it", () => {
  assert.equal(dayHeading("2026-12-23", "2026-12-23", "tr"), "Bugün");
  assert.equal(dayHeading("2026-12-22", "2026-12-23", "tr"), "Dün");
  assert.equal(dayHeading("2026-12-12", "2026-12-23", "tr"), "12 Aralık");
  assert.equal(dayHeading("2025-12-12", "2026-12-23", "tr"), "12 Aralık 2025");
  assert.equal(dayHeading("2026-12-31", "2027-01-01", "de"), "Gestern");
});
