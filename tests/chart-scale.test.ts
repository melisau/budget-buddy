import assert from "node:assert/strict";
import test from "node:test";
import { compressedTicks, scaled, shouldCompress } from "../lib/finance/chart-scale.ts";

test("one huge day among small ones compresses the axis", () => {
  assert.equal(shouldCompress([0, 300_000, 0, 7_000_000, 450, 800, 1_200, 0]), true);
});

test("amounts of a similar size keep a linear axis", () => {
  assert.equal(shouldCompress([0, 1_200, 900, 2_000, 0, 1_500]), false);
  assert.equal(shouldCompress([0, 0, 7_000_000]), false, "a single amount has nothing to flatten");
  assert.equal(shouldCompress([]), false);
});

test("the compressed axis places amounts by their number of digits", () => {
  assert.equal(scaled(0, true), 0);
  assert.equal(scaled(999, true), 3);
  assert.equal(scaled(999, false), 999);
  const axis = compressedTicks(7_000_000);
  assert.equal(axis.top, 7);
  assert.deepEqual(axis.ticks.map((tick) => tick.value), [0, 1_000, 100_000, 10_000_000]);
  assert.ok(axis.ticks.length <= 5);
  assert.deepEqual(compressedTicks(0).ticks.map((tick) => tick.value), [0, 10]);
});
