import assert from "node:assert/strict";
import test from "node:test";
import { plainReply } from "../lib/assistant-reply.ts";

test("plainReply removes Markdown marks", () => {
  assert.equal(plainReply("### Özet\n**Market:** 6.464 TRY\n* Kahve"), "Özet\nMarket: 6.464 TRY\n- Kahve");
});

test("plainReply turns a table into lines", () => {
  assert.equal(plainReply("| A | B |\n|---|---|\n| 1 | 2 |"), "A · B\n1 · 2");
});

test("plainReply leaves plain text alone", () => {
  assert.equal(plainReply("Bu ay 1.934,50 TRY harcadın.\n- Market"), "Bu ay 1.934,50 TRY harcadın.\n- Market");
});

test("plainReply unfolds a table squeezed onto one line", () => {
  assert.equal(
    plainReply("Harcamaların: | Kategori | Toplam | |----------|-------| | **Market** | 6464 | | Kafe | 1934 |"),
    "Harcamaların:\nKategori · Toplam\nMarket · 6464\nKafe · 1934",
  );
});
