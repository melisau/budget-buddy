import assert from "node:assert/strict";
import test from "node:test";
import { parseAmount } from "../lib/finance/csv-import.ts";

test("an opening balance accepts Turkish and plain input", () => {
  for (const [text, amount] of [["0", 0], ["1250", 1250], ["1250.5", 1250.5], ["1250,50", 1250.5], ["1.250", 1250], ["1.250,50", 1250.5], ["-200,5", -200.5]] as const) assert.equal(parseAmount(text), amount);
  for (const text of ["", "-", "abc"]) assert.ok(Number.isNaN(parseAmount(text)));
});
