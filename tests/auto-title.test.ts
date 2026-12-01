import assert from "node:assert/strict";
import test from "node:test";
import { titleForCategory } from "../lib/finance/auto-title.ts";

test("an empty description takes the category name", () => {
  assert.equal(titleForCategory("", "", "Market"), "Market");
  assert.equal(titleForCategory("  ", "", "Market"), "Market");
});

test("an untouched filled description follows the category", () => {
  assert.equal(titleForCategory("Market", "Market", "Ulaşım"), "Ulaşım");
  assert.equal(titleForCategory("Market", "Market", ""), "");
});

test("text the user wrote or extended is kept", () => {
  assert.equal(titleForCategory("Migros", "", "Market"), "Migros");
  assert.equal(titleForCategory("Market, haftalık", "Market", "Ulaşım"), "Market, haftalık");
});
