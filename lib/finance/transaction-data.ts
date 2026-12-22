import { AccessError, requireFamilyWriteAccess, type AppUser } from "@/lib/auth/authorization";
import { isSameTransaction } from "@/lib/finance/idempotency";
import { fetchAllRows } from "@/lib/supabase/query";
import { getSupabaseServerClient } from "@/lib/supabase/server";
import { ensureDefaultAccount } from "@/lib/finance/default-account";
import { ensureDefaultCategories } from "@/lib/finance/default-categories";
import { encodeCursor, filterPage, type PageQuery } from "@/lib/finance/transaction-page";

export type TransactionPayload = {
  type: "income" | "expense";
  amount: number;
  title: string;
  categoryId: string;
  accountId?: string;
  date: string;
  note?: string;
  familyGroupId?: string;
};

const transactionSelect = "id, type, amount, title, note, transaction_date, created_at, family_group_id, owner_user_id, created_by_user_id, receipt_path, receipt_content_type, transfer_group_id, account:accounts(id, name, currency), category:categories(id, name)";
type Named = { id: string; name: string };
type AccountRef = Named & { currency: string };
type TransactionRow = { id: string; type: string; amount: number | string; title: string; note: string | null; transaction_date: string; created_at: string; family_group_id: string | null; owner_user_id: string | null; created_by_user_id: string | null; receipt_path: string | null; receipt_content_type: string | null; transfer_group_id: string | null; account: AccountRef | AccountRef[] | null; category: Named | Named[] | null };

async function assertPersonalReferences(user: AppUser, payload: TransactionPayload) {
  const supabase = getSupabaseServerClient();
  const [accountResult, categoryResult] = await Promise.all([
    payload.accountId
      ? supabase.from("accounts").select("id").eq("id", payload.accountId).eq("user_id", user.id).maybeSingle()
      : Promise.resolve({ data: { id: null }, error: null }),
    supabase.from("categories").select("id, type").eq("id", payload.categoryId).eq("user_id", user.id).maybeSingle(),
  ]);

  if (accountResult.error) throw new Error(`Unable to validate the selected account: ${accountResult.error.message}`);
  if (categoryResult.error) throw new Error(`Unable to validate the selected category: ${categoryResult.error.message}`);
  if (!accountResult.data || !categoryResult.data || categoryResult.data.type !== payload.type) {
    throw new Error("The selected account or category is unavailable.");
  }
}

export async function listTransactionData(user: AppUser) {
  await ensureDefaultCategories(user.id);
  const supabase = getSupabaseServerClient();
  const { data: memberships, error: membershipError } = await supabase
    .from("family_members")
    .select("family_group_id")
    .eq("user_id", user.id)
    .eq("invitation_status", "accepted");

  if (membershipError) throw new Error(`Unable to look up family memberships: ${membershipError.message}`);

  const familyIds = memberships.map((membership) => membership.family_group_id);
  const [personalResult, familyResult, accountsResult, categoriesResult] = await Promise.all([
    fetchAllRows<TransactionRow>(() => supabase.from("transactions").select(transactionSelect).eq("user_id", user.id).order("transaction_date", { ascending: false }).order("created_at", { ascending: false })),
    familyIds.length
      ? fetchAllRows<TransactionRow>(() => supabase.from("transactions").select(transactionSelect).in("family_group_id", familyIds).order("transaction_date", { ascending: false }).order("created_at", { ascending: false }))
      : Promise.resolve({ data: [] as TransactionRow[], error: null }),
    supabase.from("accounts").select("id, name, currency").eq("user_id", user.id).is("archived_at", null).order("name"),
    supabase.from("categories").select("id, name, type").eq("user_id", user.id).order("name"),
  ]);

  const failed = personalResult.error ?? familyResult.error ?? accountsResult.error ?? categoriesResult.error;
  if (failed) throw new Error(`Unable to load transaction data: ${(failed as { message?: string }).message ?? "unknown error"}`);

  const transactions = [...(personalResult.data ?? []), ...(familyResult.data ?? [])];
  const uniqueTransactions = [...new Map(transactions.map((transaction) => [transaction.id, transaction])).values()]
    .sort((left, right) => `${right.transaction_date}${right.id}`.localeCompare(`${left.transaction_date}${left.id}`));

  return {
    transactions: uniqueTransactions,
    accounts: accountsResult.data ?? [],
    categories: categoriesResult.data ?? [],
  };
}

function firstOf<T>(value: T | T[] | null) {
  return Array.isArray(value) ? value[0] ?? null : value;
}

async function accountCurrencies(ids: (string | undefined)[]) {
  const unique = [...new Set(ids.filter((id) => id !== undefined))];
  if (!unique.length) return new Map<string, string>();
  const { data, error } = await getSupabaseServerClient().from("accounts").select("id, currency").in("id", unique);
  if (error) throw new Error(`Unable to load account currencies: ${error.message}`);
  return new Map(data.map((account) => [account.id as string, account.currency as string]));
}

/** One page of visible transactions, newest first, with the form options. */
export async function listTransactionPage(user: AppUser, page: PageQuery) {
  if (page.filter) {
    // The SQL page has no filters. This reads the full list, like the web's
    // transactions page; move the filters into SQL if that gets slow.
    const { transactions, accounts, categories } = await listTransactionData(user);
    const { rows, nextCursor } = filterPage(
      transactions.map((row) => ({ ...row, account: firstOf(row.account), category: firstOf(row.category) })),
      page,
    );
    return { transactions: rows, nextCursor, accounts, categories };
  }
  await ensureDefaultCategories(user.id);
  const supabase = getSupabaseServerClient();
  const [rowsResult, accountsResult, categoriesResult] = await Promise.all([
    supabase.rpc("list_transactions_page", {
      p_user_id: user.id,
      p_limit: page.limit + 1,
      p_before_date: page.cursor?.date ?? null,
      p_before_created: page.cursor?.createdAt ?? null,
      p_before_id: page.cursor?.id ?? null,
      p_query: page.query,
    }),
    supabase.from("accounts").select("id, name, currency").eq("user_id", user.id).is("archived_at", null).order("name"),
    supabase.from("categories").select("id, name, type").eq("user_id", user.id).order("name"),
  ]);
  const failed = rowsResult.error ?? accountsResult.error ?? categoriesResult.error;
  if (failed) throw new Error(`Unable to load transactions: ${failed.message}`);

  const rows = (rowsResult.data ?? []) as TransactionRow[];
  const hasMore = rows.length > page.limit;
  const transactions = rows.slice(0, page.limit);
  const last = transactions.at(-1);
  // The SQL page has no currencies. The IDs come from rows the user may see,
  // so this also covers family members' accounts.
  const currencies = await accountCurrencies(transactions.map((row) => firstOf(row.account)?.id));
  return {
    transactions: transactions.map((row) => {
      const account = firstOf(row.account);
      return { ...row, account: account && { ...account, currency: currencies.get(account.id) } };
    }),
    nextCursor: hasMore && last ? encodeCursor({ date: last.transaction_date, createdAt: last.created_at, id: last.id }) : null,
    accounts: accountsResult.data ?? [],
    categories: categoriesResult.data ?? [],
  };
}

/**
 * Creates a transaction. With a request ID, a retry of the same request returns
 * the transaction stored the first time instead of creating a second one.
 */
export async function createTransaction(user: AppUser, payload: TransactionPayload, requestId?: string) {
  await assertPersonalReferences(user, payload);
  const supabase = getSupabaseServerClient();

  if (payload.familyGroupId) {
    await requireFamilyWriteAccess(user.id, payload.familyGroupId);
  }
  if (requestId) {
    const replay = await findByRequestId(user, requestId, payload);
    if (replay) return { transaction: replay, replayed: true };
  }
  const accountId = payload.accountId ?? await ensureDefaultAccount(user.id);

  const { data, error } = await supabase
    .from("transactions")
    .insert({
      user_id: user.id,
      owner_user_id: user.id,
      created_by_user_id: user.id,
      family_group_id: payload.familyGroupId ?? null,
      account_id: accountId,
      category_id: payload.categoryId,
      type: payload.type,
      amount: payload.amount,
      title: payload.title,
      note: payload.note || null,
      transaction_date: payload.date,
      client_request_id: requestId ?? null,
    })
    .select(transactionSelect)
    .single();

  // Two copies of one request raced: the other one stored it first.
  if (error?.code === "23505" && requestId) {
    const replay = await findByRequestId(user, requestId, payload);
    if (replay) return { transaction: replay, replayed: true };
  }
  if (error) throw new Error(`Unable to create the transaction: ${error.message}`);
  return { transaction: data, replayed: false };
}

async function findByRequestId(user: AppUser, requestId: string, payload: TransactionPayload) {
  const { data, error } = await getSupabaseServerClient()
    .from("transactions")
    .select(transactionSelect)
    .eq("user_id", user.id)
    .eq("client_request_id", requestId)
    .maybeSingle();
  if (error) throw new Error(`Unable to check the request ID: ${error.message}`);
  if (!data) return null;
  if (!isSameTransaction(data, payload)) throw new AccessError("This request ID was already used for another transaction.", 409);
  return data;
}

export async function updateTransaction(user: AppUser, transactionId: string, payload: TransactionPayload) {
  await assertPersonalReferences(user, payload);
  const supabase = getSupabaseServerClient();
  const existing = await supabase.from("transactions").select("transfer_group_id").eq("id", transactionId).maybeSingle();
  if (existing.error) throw new Error(`Unable to look up the transaction: ${existing.error.message}`);
  // Changing one side would leave the two accounts disagreeing.
  if (existing.data?.transfer_group_id) throw new AccessError("A transfer cannot be edited. Delete it and add it again.", 409);
  const accountId = payload.accountId ?? await ensureDefaultAccount(user.id);
  const { data, error } = await supabase
    .from("transactions")
    .update({
      account_id: accountId,
      category_id: payload.categoryId,
      type: payload.type,
      amount: payload.amount,
      title: payload.title,
      note: payload.note || null,
      transaction_date: payload.date,
    })
    .eq("id", transactionId)
    .select(transactionSelect)
    .single();

  if (error) throw new Error(`Unable to update the transaction: ${error.message}`);
  return data;
}

/** Deleting one side of a transfer deletes the other side too. */
export async function deleteTransaction(transactionId: string) {
  const supabase = getSupabaseServerClient();
  const { data: transaction, error: lookupError } = await supabase.from("transactions").select("receipt_path, user_id, transfer_group_id").eq("id", transactionId).maybeSingle();
  if (lookupError) throw new Error(`Unable to look up the transaction receipt: ${lookupError.message}`);
  const removal = supabase.from("transactions").delete();
  const { error } = await (transaction?.transfer_group_id
    ? removal.eq("transfer_group_id", transaction.transfer_group_id).eq("user_id", transaction.user_id)
    : removal.eq("id", transactionId));
  if (error) throw new Error(`Unable to delete the transaction: ${error.message}`);
  return transaction?.receipt_path ?? null;
}
