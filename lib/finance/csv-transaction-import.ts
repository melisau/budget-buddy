import { AccessError, type AppUser } from "@/lib/auth/authorization";
import { matchCategoryRule } from "@/lib/finance/category-rules";
import { loadCategoryRules } from "@/lib/finance/category-rules-service";
import { ensureAccountInCurrency, ensureDefaultAccount } from "@/lib/finance/default-account";
import { ensureDefaultCategories } from "@/lib/finance/default-categories";
import { fetchAllRows } from "@/lib/supabase/query";
import { getSupabaseServerClient } from "@/lib/supabase/server";

export type CsvTransactionInput = { title: string; category: string; accountName: string; transactionDate: string; amount: number; type: "income" | "expense"; currency?: string };

const normal = (value: string) => value.trim().toLocaleLowerCase("tr-TR");
// What the CSV parser puts in when the file has no category column.
const unspecifiedCategories = new Set(["", "uncategorized", "kategorisiz"]);
const fallbackCategory = { income: "Other income", expense: "Other expenses" } as const;

/**
 * Imports reviewed CSV rows. A row's category is, in order: the category named
 * in the file (when the user has it), the user's first matching category rule,
 * or "Other income" / "Other expenses". A row never fails because its category
 * is unknown, and an unknown or missing account uses the user's default account.
 */
export async function importPersonalCsvTransactions(user: AppUser, rows: CsvTransactionInput[]) {
  if (!rows.length) return { imported: 0, duplicates: 0, categorizedByRule: 0, uncategorized: 0 };
  if (rows.length > 500) throw new AccessError("A maximum of 500 rows can be imported at once.", 409);
  await ensureDefaultCategories(user.id);
  const supabase = getSupabaseServerClient();
  const [accountsResult, categoriesResult, existingResult, rules] = await Promise.all([
    supabase.from("accounts").select("id, name, currency").eq("user_id", user.id).is("archived_at", null).order("created_at"),
    supabase.from("categories").select("id, name, type").eq("user_id", user.id),
    fetchAllRows<{ title: string; amount: number; type: string; transaction_date: string; account_id: string | null }>(() => supabase.from("transactions").select("id, title, amount, type, transaction_date, account_id").eq("user_id", user.id).is("family_group_id", null)),
    loadCategoryRules(user.id),
  ]);
  const failed = accountsResult.error ?? categoriesResult.error ?? existingResult.error;
  if (failed) throw new Error(`Unable to prepare the CSV import: ${(failed as { message?: string }).message ?? "unknown error"}`);
  const accounts = accountsResult.data ?? [];
  const categories = new Map((categoriesResult.data ?? []).map((item) => [`${item.type}:${normal(item.name)}`, item.id]));
  // Counted, not just present: two equal coffees on one day are two transactions,
  // and importing the same file again still adds nothing.
  const existing = new Map<string, number>();
  for (const item of existingResult.data ?? []) {
    const key = `${item.account_id}|${item.type}|${Number(item.amount)}|${item.transaction_date}|${normal(item.title)}`;
    existing.set(key, (existing.get(key) ?? 0) + 1);
  }
  const inserts: Record<string, unknown>[] = [];
  let duplicates = 0;
  let categorizedByRule = 0;
  let uncategorized = 0;
  const created = new Map<string, string | null>();
  // The named account (in the row's currency when it says one), else the first
  // account in that currency, else the default account.
  async function accountFor(row: CsvTransactionInput) {
    const matches = row.currency ? accounts.filter((item) => item.currency === row.currency) : accounts;
    const known = matches.find((item) => normal(item.name) === normal(row.accountName)) ?? (row.currency ? matches[0] : undefined);
    if (known) return known.id as string;
    const key = row.currency ?? "";
    if (!created.has(key)) created.set(key, row.currency ? await ensureAccountInCurrency(user.id, row.currency) : await ensureDefaultAccount(user.id));
    return created.get(key) ?? null;
  }
  for (const row of rows) {
    const accountId = await accountFor(row);
    let categoryId = unspecifiedCategories.has(normal(row.category)) ? undefined : categories.get(`${row.type}:${normal(row.category)}`);
    let byRule = false;
    if (!categoryId) {
      const rule = matchCategoryRule(row.title, row.type, rules);
      if (rule && [...categories.values()].includes(rule.categoryId)) { categoryId = rule.categoryId; byRule = true; }
    }
    let isFallback = false;
    if (!categoryId) { categoryId = categories.get(`${row.type}:${normal(fallbackCategory[row.type])}`); isFallback = true; }
    if (!categoryId) throw new Error(`Row "${row.title}" has no category and the default category is missing.`);
    const key = `${accountId}|${row.type}|${row.amount}|${row.transactionDate}|${normal(row.title)}`;
    const already = existing.get(key) ?? 0;
    if (already > 0) { existing.set(key, already - 1); duplicates += 1; continue; }
    if (byRule) categorizedByRule += 1;
    if (isFallback) uncategorized += 1;
    inserts.push({ user_id: user.id, owner_user_id: user.id, created_by_user_id: user.id, account_id: accountId, category_id: categoryId, type: row.type, amount: row.amount, title: row.title.trim(), transaction_date: row.transactionDate, note: "Imported from CSV" });
  }
  if (inserts.length) { const { error } = await supabase.from("transactions").insert(inserts); if (error) throw new Error(`Unable to import the CSV rows: ${error.message}`); }
  return { imported: inserts.length, duplicates, categorizedByRule, uncategorized };
}
