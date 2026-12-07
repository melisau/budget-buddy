import assert from "node:assert/strict";
import { readFile, readdir } from "node:fs/promises";
import test from "node:test";
import { de } from "../lib/i18n/de.ts";
import { fill, localized } from "../lib/i18n/localized.ts";
import { tr } from "../lib/i18n/tr.ts";

const placeholders = (text: string) => [...text.matchAll(/\{(\w+)\}/g)].map((match) => match[1]).sort();

test("every English text has a Turkish and a German version", () => {
  const keys = new Set([...Object.keys(tr), ...Object.keys(de)]);
  assert.deepEqual([...keys].filter((key) => !(key in tr)), [], "missing in lib/i18n/tr.ts");
  assert.deepEqual([...keys].filter((key) => !(key in de)), [], "missing in lib/i18n/de.ts");
});

test("translations keep the same {placeholders} as the English text", () => {
  for (const [name, table] of [["tr", tr], ["de", de]] as const) {
    for (const [english, translated] of Object.entries(table)) {
      assert.deepEqual(placeholders(translated), placeholders(english), `${name}: "${english}"`);
    }
  }
});

async function sources(dir: string): Promise<string[]> {
  const entries = await readdir(new URL(`../${dir}/`, import.meta.url), { withFileTypes: true, recursive: true });
  return entries.filter((entry) => entry.isFile() && /\.tsx?$/.test(entry.name)).map((entry) => `${entry.parentPath}/${entry.name}`);
}

test("texts the screens look up with t() or localized() are in both tables", async () => {
  const missing = new Set<string>();
  for (const file of [...await sources("app"), ...await sources("components")]) {
    const text = await readFile(file, "utf8");
    for (const match of text.matchAll(/\b(?:t|localized)\("((?:[^"\\]|\\.)*)"/g)) {
      const english = JSON.parse(`"${match[1]}"`) as string;
      if (!(english in tr) || !(english in de)) missing.add(english);
    }
  }
  assert.deepEqual([...missing].sort(), []);
});

test("localized() reads Turkish and German from the tables", () => {
  assert.equal(localized("Dashboard", "tr"), "Genel Bakış");
  assert.equal(localized("Dashboard", "de"), "Übersicht");
  assert.equal(localized("Dashboard", "en"), "Dashboard");
  assert.equal(fill(localized("You saved {amount} this month.", "tr"), { amount: "₺10" }), "Bu ay ₺10 biriktirdin.");
  assert.equal(fill("{a} and {b}", { a: 1 }), "1 and {b}");
});
