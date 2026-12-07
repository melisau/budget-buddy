import assert from "node:assert/strict";
import test from "node:test";
import { transferTitle } from "../lib/finance/transfer-title.ts";

test("transferTitle names transfers in the reader's language", () => {
  assert.equal(transferTitle("Transfer to Nakit", "tr"), "Nakit hesabına transfer");
  assert.equal(transferTitle("Transfer from Genç", "tr"), "Genç hesabından transfer");
  assert.equal(transferTitle("Transfer to Bar", "de"), "Übertrag an Bar");
  assert.equal(transferTitle("Transfer from Cash", "en"), "Transfer from Cash");
});

test("transferTitle leaves other titles alone", () => {
  assert.equal(transferTitle("Lolipop", "tr"), "Lolipop");
});
