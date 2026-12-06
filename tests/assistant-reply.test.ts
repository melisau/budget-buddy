import assert from "node:assert/strict";
import test from "node:test";
import { plainReply } from "../lib/assistant-reply.ts";

test("plainReply removes Markdown marks", () => {
  assert.equal(plainReply("### Özet\n**Market:** 6.464 TRY\n* Kahve"), "Özet\nMarket: 6.464 TRY\n- Kahve");
});

test("plainReply drops table divider rows", () => {
  assert.equal(plainReply("| A | B |\n|---|---|\n| 1 | 2 |"), "| A | B |\n| 1 | 2 |");
});

test("plainReply leaves plain text alone", () => {
  assert.equal(plainReply("Bu ay 1.934,50 TRY harcadın.\n- Market"), "Bu ay 1.934,50 TRY harcadın.\n- Market");
});
