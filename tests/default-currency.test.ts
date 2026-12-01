import assert from "node:assert/strict";
import test from "node:test";
import { pickDefaultCurrency } from "../lib/finance/default-currency-rule.ts";

test("a summary starts with the main currency, unless every account uses another one", () => {
  assert.equal(pickDefaultCurrency("EUR", []), "EUR");
  assert.equal(pickDefaultCurrency("EUR", [{ currency: "TRY" }, { currency: "EUR" }]), "EUR");
  assert.equal(pickDefaultCurrency("EUR", [{ currency: "TRY" }, { currency: "USD" }]), "TRY");
});
