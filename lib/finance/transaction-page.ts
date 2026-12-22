import { z } from "zod";
import { isRealDate } from "@/lib/finance/amount";

export const DEFAULT_PAGE_SIZE = 50;
export const MAX_PAGE_SIZE = 100;

export type PageCursor = { date: string; createdAt: string; id: string };

const cursorSchema = z.object({
  date: z.string().regex(/^\d{4}-\d{2}-\d{2}$/),
  createdAt: z.string().datetime({ offset: true }),
  id: z.string().uuid(),
}).strict();

/** An opaque cursor: the sort key of the last transaction on the previous page. */
export function encodeCursor(cursor: PageCursor) {
  return Buffer.from(JSON.stringify(cursor)).toString("base64url");
}

export function decodeCursor(value: string): PageCursor | null {
  if (value.length > 300) return null;
  try {
    const parsed = cursorSchema.safeParse(JSON.parse(Buffer.from(value, "base64url").toString("utf8")));
    return parsed.success ? parsed.data : null;
  } catch {
    return null;
  }
}

/** The same choices as the Filters sheet on the web; dates are inclusive. */
export type TransactionFilter = {
  type?: "income" | "expense";
  account?: string;
  category?: string;
  from?: string;
  to?: string;
};

const day = z.string().refine(isRealDate);
const filterSchema = z.object({
  type: z.enum(["income", "expense"]).optional(),
  account: z.string().uuid().optional(),
  category: z.string().uuid().optional(),
  from: day.optional(),
  to: day.optional(),
});

export type PageQuery = { limit: number; cursor: PageCursor | null; query: string | null; filter: TransactionFilter | null };

/** Returns null when the request does not ask for paging, or "invalid" for bad input. */
export function readPageQuery(params: URLSearchParams): PageQuery | "invalid" | null {
  if (!params.has("limit")) return null;
  const limit = Number(params.get("limit"));
  if (!Number.isInteger(limit) || limit < 1 || limit > MAX_PAGE_SIZE) return "invalid";
  const rawCursor = params.get("cursor");
  const cursor = rawCursor ? decodeCursor(rawCursor) : null;
  if (rawCursor && !cursor) return "invalid";
  const query = params.get("q")?.trim() ?? "";
  if (query.length > 100) return "invalid";
  const filter = filterSchema.safeParse(Object.fromEntries(
    Object.keys(filterSchema.shape).flatMap((key) => params.get(key) ? [[key, params.get(key)]] : []),
  ));
  if (!filter.success) return "invalid";
  return { limit, cursor, query: query || null, filter: Object.keys(filter.data).length ? filter.data : null };
}

type FilterableRow = {
  id: string;
  type: string;
  title: string;
  transaction_date: string;
  created_at: string;
  account: { id: string } | null;
  category: { id: string } | null;
};

/** One page of the matching rows, in the order of the SQL page: date, creation time, ID, newest first. */
export function filterPage<Row extends FilterableRow>(rows: Row[], page: PageQuery) {
  const { type, account, category, from, to } = page.filter ?? {};
  const query = page.query?.toLowerCase();
  const compare = (left: string[], right: string[]) => {
    const at = left.findIndex((value, index) => value !== right[index]);
    return at === -1 ? 0 : left[at] < right[at] ? -1 : 1;
  };
  const key = (row: Row) => [row.transaction_date, row.created_at, row.id];
  const before = page.cursor && [page.cursor.date, page.cursor.createdAt, page.cursor.id];
  const matches = rows
    .filter((row) => (!type || row.type === type)
      && (!account || row.account?.id === account)
      && (!category || row.category?.id === category)
      && (!from || row.transaction_date >= from)
      && (!to || row.transaction_date <= to)
      && (!query || row.title.toLowerCase().includes(query))
      && (!before || compare(key(row), before) < 0))
    .sort((left, right) => compare(key(right), key(left)));
  const shown = matches.slice(0, page.limit);
  const last = shown.at(-1);
  return {
    rows: shown,
    nextCursor: last && matches.length > page.limit
      ? encodeCursor({ date: last.transaction_date, createdAt: last.created_at, id: last.id })
      : null,
  };
}
