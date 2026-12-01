import assert from "node:assert/strict";
import test from "node:test";
import { formatCurrency, formatNumber } from "../lib/finance/currency.ts";

test("amounts keep their cents instead of being rounded", () => {
  assert.equal(formatCurrency(85.4), "₺85,40");
  assert.equal(formatCurrency(933.8), "₺933,80");
  assert.equal(formatCurrency(1250, "USD"), "$1,250.00");
  assert.equal(formatNumber(85.4, "tr"), "85,40");
});
