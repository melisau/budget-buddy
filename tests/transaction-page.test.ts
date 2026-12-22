import assert from "node:assert/strict";
import { test } from "node:test";
import { decodeCursor, encodeCursor, filterPage, readPageQuery } from "../lib/finance/transaction-page.ts";

const cursor = { date: "2026-11-24", createdAt: "2026-11-24T10:00:00.123456+00:00", id: "11111111-1111-4111-8111-111111111111" };

test("a cursor round-trips", () => {
  assert.deepEqual(decodeCursor(encodeCursor(cursor)), cursor);
});

test("rejects tampered cursors", () => {
  assert.equal(decodeCursor("not-a-cursor"), null);
  assert.equal(decodeCursor(encodeCursor({ ...cursor, id: "1; drop table" })), null);
});

test("keeps the old full list when no limit is given", () => {
  assert.equal(readPageQuery(new URLSearchParams("")), null);
});

test("reads a page request", () => {
  const page = readPageQuery(new URLSearchParams(`limit=50&q=%20market%20&cursor=${encodeCursor(cursor)}`));
  assert.deepEqual(page, { limit: 50, cursor, query: "market", filter: null });
});

test("rejects bad limits, cursors and long searches", () => {
  for (const query of ["limit=0", "limit=101", "limit=abc", "limit=10&cursor=bad", `limit=10&q=${"a".repeat(101)}`]) {
    assert.equal(readPageQuery(new URLSearchParams(query)), "invalid", query);
  }
});

const account = "22222222-2222-4222-8222-222222222222";
const category = "33333333-3333-4333-8333-333333333333";

test("reads the filters of a page request", () => {
  const page = readPageQuery(new URLSearchParams(`limit=50&type=expense&account=${account}&category=${category}&from=2026-11-01&to=2026-11-30`));
  assert.deepEqual(page, { limit: 50, cursor: null, query: null, filter: { type: "expense", account, category, from: "2026-11-01", to: "2026-11-30" } });
});

test("rejects bad filters and ignores empty ones", () => {
  for (const query of ["type=transfer", "account=1", "category=x", "from=2026-02-30", "to=tomorrow"]) {
    assert.equal(readPageQuery(new URLSearchParams(`limit=10&${query}`)), "invalid", query);
  }
  assert.deepEqual(readPageQuery(new URLSearchParams("limit=10&type=&from=")), { limit: 10, cursor: null, query: null, filter: null });
});

function row(index: number, changes: object = {}) {
  return {
    id: `${String(index).padStart(8, "0")}-1111-4111-8111-111111111111`,
    type: "expense",
    title: "Market",
    transaction_date: "2026-11-10",
    created_at: "2026-11-10T10:00:00+00:00",
    account: { id: account },
    category: { id: category },
    ...changes,
  };
}

test("filters by type, account, category, dates and search together", () => {
  const rows = [
    row(1),
    row(2, { type: "income" }),
    row(3, { account: null }),
    row(4, { category: { id: account } }),
    row(5, { transaction_date: "2026-10-31" }),
    row(6, { transaction_date: "2026-12-01" }),
    row(7, { title: "Rent" }),
    row(8, { transaction_date: "2026-11-01" }),
    row(9, { transaction_date: "2026-11-30" }),
  ];
  const filter = { type: "expense" as const, account, category, from: "2026-11-01", to: "2026-11-30" };
  const page = filterPage(rows, { limit: 50, cursor: null, query: "MARK", filter });
  assert.deepEqual(page.rows.map((item) => Number(item.id.slice(0, 8))), [9, 1, 8]);
  assert.equal(page.nextCursor, null);
});

test("pages through filtered rows without repeating or skipping any", () => {
  const rows = [
    row(1, { created_at: "2026-11-10T10:00:00.5+00:00" }),
    row(2),
    row(3),
    row(4, { transaction_date: "2026-11-12" }),
    row(5, { transaction_date: "2026-11-09", created_at: "2026-11-20T10:00:00+00:00" }),
  ];
  const seen: number[] = [];
  let next: string | null = null;
  do {
    const page: { rows: { id: string }[]; nextCursor: string | null } = filterPage(rows, { limit: 2, cursor: next ? decodeCursor(next) : null, query: null, filter: { type: "expense" } });
    seen.push(...page.rows.map((item) => Number(item.id.slice(0, 8))));
    next = page.nextCursor;
  } while (next);
  assert.deepEqual(seen, [4, 1, 3, 2, 5]);
});
