import "server-only";
import { AccessError, getAcceptedFamilyRole, type AppUser } from "@/lib/auth/authorization";
import { createDailyGate } from "@/lib/finance/daily-gate";
import { ensureDefaultAccount } from "@/lib/finance/default-account";
import { ensureDefaultCategories } from "@/lib/finance/default-categories";
import { afterSettling, dueOccurrences, monthlyEquivalent, nextDateAfterEdit, nextOccurrenceAfter, pastOccurrences, reminderIsDue, type Frequency, type ReminderDays } from "@/lib/finance/recurring";
import { todayInIstanbul } from "@/lib/notifications/rules";
import { isMissingSchemaError } from "@/lib/supabase/schema-errors";
import { getSupabaseServerClient } from "@/lib/supabase/server";

export type RecurringInput = {
  kind: "regular" | "subscription";
  type: "income" | "expense";
  title: string;
  amount: number;
  categoryId: string;
  accountId?: string;
  frequency: Frequency;
  /** Every how many weeks, months or years; missing in older apps. */
  interval?: number;
  startDate: string;
  endDate?: string;
  /** Days before the date to remind; null creates the transaction automatically. */
  reminderDays?: ReminderDays | null;
  /** A family group the user belongs to that sees this item as an upcoming payment. */
  sharedFamilyGroupId?: string | null;
  /** New items only: record the payments between a past start date and yesterday as already made. */
  recordPast?: boolean;
};

type JoinedRow = { id: string; name: string; currency?: string };
type Joined = JoinedRow | JoinedRow[] | null;
const first = (value: Joined) => (Array.isArray(value) ? value[0] ?? null : value);

const columns = "id, kind, type, title, amount, frequency, interval_count, start_date, next_date, end_date, active, reminder_days, shared_family_group_id, category:categories(id, name), account:accounts(id, name, currency)";

function toClient(row: Record<string, unknown>) {
  const category = first(row.category as Joined);
  const account = first(row.account as Joined);
  const amount = Number(row.amount);
  const frequency = row.frequency as Frequency;
  const interval = Number(row.interval_count);
  return {
    id: String(row.id),
    kind: row.kind === "subscription" ? "subscription" as const : "regular" as const,
    type: row.type === "income" ? "income" as const : "expense" as const,
    title: String(row.title),
    amount,
    frequency,
    interval,
    monthlyAmount: monthlyEquivalent(amount, frequency, interval),
    startDate: String(row.start_date),
    nextDate: String(row.next_date),
    endDate: typeof row.end_date === "string" ? row.end_date : null,
    active: row.active === true,
    reminderDays: typeof row.reminder_days === "number" ? row.reminder_days : null,
    sharedFamilyGroupId: typeof row.shared_family_group_id === "string" ? row.shared_family_group_id : null,
    categoryId: category?.id ?? "",
    categoryName: category?.name ?? "",
    accountId: account?.id ?? "",
    accountName: account?.name ?? "",
  };
}

async function mainCurrency(userId: string): Promise<string> {
  const { data, error } = await getSupabaseServerClient().from("users").select("currency").eq("id", userId).single();
  if (error) throw error;
  return (data.currency as string | null) ?? "TRY";
}

/** Amounts are in the main currency, so a transaction may only go to an account in it. */
async function payingAccount(userId: string, accountId: string | null, currency: string): Promise<string | null> {
  if (accountId) {
    const { data, error } = await getSupabaseServerClient().from("accounts").select("currency").eq("id", accountId).eq("user_id", userId).maybeSingle();
    if (error) throw error;
    if (data?.currency === currency) return accountId;
  }
  return ensureDefaultAccount(userId);
}

async function assertReferences(user: AppUser, input: RecurringInput) {
  const supabase = getSupabaseServerClient();
  const [currency, category, account] = await Promise.all([
    mainCurrency(user.id),
    supabase.from("categories").select("id, type").eq("id", input.categoryId).eq("user_id", user.id).maybeSingle(),
    input.accountId ? supabase.from("accounts").select("id, currency").eq("id", input.accountId).eq("user_id", user.id).maybeSingle() : Promise.resolve({ data: { id: null, currency: null as string | null }, error: null }),
  ]);
  if (category.error) throw category.error;
  if (account.error) throw account.error;
  if (!category.data || !account.data || category.data.type !== input.type) throw new Error("The selected account or category is unavailable.");
  if (input.accountId && account.data.currency !== currency) throw new AccessError("Choose an account in your main currency.", 409);
  // Sharing is only possible with a group the user is an accepted member of.
  if (input.sharedFamilyGroupId && !await getAcceptedFamilyRole(user.id, input.sharedFamilyGroupId)) throw new AccessError("Family group not found.", 404);
}

/** Dates before today are never back-filled; the schedule starts at the first date that is not in the past. */
function firstNextDate(input: RecurringInput, today: string) {
  return input.startDate >= today ? input.startDate : nextOccurrenceAfter(input.startDate, input.frequency, yesterday(today), input.interval);
}

function yesterday(today: string) {
  const date = new Date(`${today}T00:00:00Z`);
  date.setUTCDate(date.getUTCDate() - 1);
  return date.toISOString().slice(0, 10);
}

/**
 * Turns every item whose date has come into real transactions. Safe to call on
 * every page load: the database refuses a second transaction for the same
 * item and date, so repeated or concurrent calls create each one only once.
 * Returns how many transactions it created; 0 when the migration is missing.
 */
export async function materializeDueRecurring(user: AppUser): Promise<number> {
  const supabase = getSupabaseServerClient();
  const today = todayInIstanbul();
  // Items with a reminder wait for the user to mark the payment as paid or skipped.
  const due = await supabase.from("recurring_items")
    .select("id, kind, type, title, amount, category_id, account_id, frequency, interval_count, start_date, next_date, end_date")
    .eq("user_id", user.id).eq("active", true).lte("next_date", today).is("reminder_days", null);
  if (due.error) {
    if (isMissingSchemaError(due.error)) return 0;
    throw due.error;
  }
  const currency = due.data?.length ? await mainCurrency(user.id) : "";
  let created = 0;
  for (const item of due.data ?? []) {
    const result = dueOccurrences({ startDate: item.start_date, frequency: item.frequency as Frequency, interval: item.interval_count, nextDate: item.next_date, endDate: item.end_date }, today);
    if (result.dates.length) {
      const accountId = await payingAccount(user.id, item.account_id, currency);
      const { data, error } = await supabase.from("transactions").upsert(
        result.dates.map((date) => ({
          user_id: user.id, owner_user_id: user.id, created_by_user_id: user.id,
          account_id: accountId, category_id: item.category_id, type: item.type,
          amount: item.amount, title: item.title, transaction_date: date, recurring_item_id: item.id,
        })),
        { onConflict: "recurring_item_id,transaction_date", ignoreDuplicates: true },
      ).select("id");
      if (error) throw error;
      created += data?.length ?? 0;
    }
    const { error } = await supabase.from("recurring_items")
      .update({ next_date: result.nextDate, active: !result.finished, updated_at: new Date().toISOString() })
      .eq("id", item.id).eq("user_id", user.id);
    if (error) throw error;
  }
  return created;
}

// Due dates only change at midnight or when an item changes, so after one
// successful run a user's items need no new check until tomorrow.
const dailyCheck = createDailyGate();

/**
 * Same as `materializeDueRecurring`, at most once a day per user, and a failure
 * never breaks the page that called it.
 */
export async function materializeDueRecurringSafely(user: AppUser): Promise<void> {
  const today = todayInIstanbul();
  if (dailyCheck.isDone(user.id, today)) return;
  try {
    await materializeDueRecurring(user);
    dailyCheck.markDone(user.id, today);
  } catch (error) {
    console.error("[recurring] could not create due transactions", error instanceof Error ? error.message : error);
  }
}

export type RecurringList = Awaited<ReturnType<typeof listRecurring>>;

export async function listRecurring(user: AppUser) {
  await ensureDefaultCategories(user.id);
  const supabase = getSupabaseServerClient();
  const unavailable = { available: false as const, items: [], categories: [], accounts: [], currency: "TRY", familyGroups: [] };
  try {
    await materializeDueRecurring(user);
  } catch (error) {
    // A failed run must not hide the items that exist.
    console.error("[recurring] could not create due transactions", error instanceof Error ? error.message : error);
  }
  const [items, categories, accounts, profile, memberships] = await Promise.all([
    supabase.from("recurring_items").select(columns).eq("user_id", user.id).order("next_date"),
    supabase.from("categories").select("id, name, type").eq("user_id", user.id).order("name"),
    supabase.from("accounts").select("id, name, currency").eq("user_id", user.id).is("archived_at", null).order("name"),
    supabase.from("users").select("currency").eq("id", user.id).single(),
    supabase.from("family_members").select("group:family_groups(id, name)").eq("user_id", user.id).eq("invitation_status", "accepted"),
  ]);
  if (isMissingSchemaError(items.error)) return unavailable;
  if (memberships.error) throw memberships.error;
  for (const result of [items, categories, accounts, profile]) if (result.error) throw result.error;
  const currency = (profile.data?.currency as string | undefined) ?? "TRY";
  return {
    available: true as const,
    // An account in another currency is not used, so it is not offered or shown either.
    items: (items.data ?? []).map((row) => {
      const account = first(row.account as Joined);
      return toClient({ ...row as unknown as Record<string, unknown>, ...(account && account.currency !== currency ? { account: null } : {}) });
    }),
    categories: categories.data ?? [],
    accounts: (accounts.data ?? []).filter((account) => account.currency === currency).map(({ id, name }) => ({ id, name })),
    currency,
    familyGroups: (memberships.data ?? []).map((row) => first(row.group as Joined)).filter((group): group is { id: string; name: string } => Boolean(group)),
  };
}

export async function createRecurring(user: AppUser, input: RecurringInput) {
  await assertReferences(user, input);
  const today = todayInIstanbul();
  const { data, error } = await getSupabaseServerClient().from("recurring_items").insert({
    user_id: user.id, kind: input.kind, type: input.type, title: input.title, amount: input.amount,
    category_id: input.categoryId, account_id: input.accountId ?? null, frequency: input.frequency, interval_count: input.interval ?? 1,
    start_date: input.startDate, next_date: firstNextDate(input, today), end_date: input.endDate ?? null,
    reminder_days: input.reminderDays ?? null,
    ...(input.sharedFamilyGroupId !== undefined ? { shared_family_group_id: input.sharedFamilyGroupId } : {}),
  }).select(columns).single();
  if (error) throw error;
  // The item exists by now, so a failure here must not make a retry create it twice.
  if (input.recordPast) {
    await recordPastPayments(user, data as Record<string, unknown>, input, today).catch((cause: unknown) => {
      console.error("[recurring] could not record past payments", cause instanceof Error ? cause.message : cause);
    });
  }
  dailyCheck.forget(user.id);
  await materializeDueRecurringSafely(user);
  return toClient(data as Record<string, unknown>);
}

/**
 * The user says the payments since a past start date were already made:
 * record them as transactions on their own dates. The schedule itself still
 * continues from the next date that is not in the past.
 */
async function recordPastPayments(user: AppUser, item: Record<string, unknown>, input: RecurringInput, today: string) {
  const dates = pastOccurrences({ startDate: input.startDate, frequency: input.frequency, interval: input.interval ?? 1, endDate: input.endDate ?? null }, today);
  if (!dates.length) return;
  const accountId = await payingAccount(user.id, input.accountId ?? null, await mainCurrency(user.id));
  const { error } = await getSupabaseServerClient().from("transactions").upsert(
    dates.map((date) => ({
      user_id: user.id, owner_user_id: user.id, created_by_user_id: user.id,
      account_id: accountId, category_id: input.categoryId, type: input.type,
      amount: input.amount, title: input.title, transaction_date: date, recurring_item_id: String(item.id),
    })),
    { onConflict: "recurring_item_id,transaction_date", ignoreDuplicates: true },
  );
  if (error) throw error;
}

export async function updateRecurring(user: AppUser, id: string, request: RecurringInput) {
  await assertReferences(user, request);
  const today = todayInIstanbul();
  const input = { ...request };
  const found = await getSupabaseServerClient().from("recurring_items").select("frequency, interval_count, start_date, next_date").eq("id", id).eq("user_id", user.id).maybeSingle();
  if (found.error) throw found.error;
  if (!found.data) return null;
  // An older app edits the item: keep "every 6 months" unless it changed the unit.
  input.interval ??= found.data.frequency === input.frequency ? found.data.interval_count as number : 1;
  // A payment already marked as paid or skipped must not come back.
  const nextDate = nextDateAfterEdit(
    { startDate: found.data.start_date, frequency: found.data.frequency as Frequency, interval: found.data.interval_count, nextDate: found.data.next_date },
    { startDate: input.startDate, frequency: input.frequency, interval: input.interval }, firstNextDate(input, today),
  );
  const { data, error } = await getSupabaseServerClient().from("recurring_items").update({
    kind: input.kind, type: input.type, title: input.title, amount: input.amount,
    category_id: input.categoryId, account_id: input.accountId ?? null, frequency: input.frequency, interval_count: input.interval,
    start_date: input.startDate, next_date: nextDate, end_date: input.endDate ?? null,
    reminder_days: input.reminderDays ?? null,
    ...(input.sharedFamilyGroupId !== undefined ? { shared_family_group_id: input.sharedFamilyGroupId } : {}),
    updated_at: new Date().toISOString(),
  }).eq("id", id).eq("user_id", user.id).select(columns).maybeSingle();
  if (error) throw error;
  dailyCheck.forget(user.id);
  return data ? toClient(data as Record<string, unknown>) : null;
}

export async function setRecurringActive(user: AppUser, id: string, active: boolean) {
  const supabase = getSupabaseServerClient();
  const found = await supabase.from("recurring_items").select("frequency, interval_count, start_date, next_date, end_date").eq("id", id).eq("user_id", user.id).maybeSingle();
  if (found.error) throw found.error;
  if (!found.data) return false;
  // Resuming never back-fills the paused time: continue from the next date that is not in the past.
  const next = nextOccurrenceAfter(found.data.start_date, found.data.frequency as Frequency, yesterday(todayInIstanbul()), found.data.interval_count);
  const { error } = await supabase.from("recurring_items")
    .update({ active, ...(active ? { next_date: next > found.data.next_date ? next : found.data.next_date } : {}), updated_at: new Date().toISOString() })
    .eq("id", id).eq("user_id", user.id);
  if (error) throw error;
  dailyCheck.forget(user.id);
  return true;
}

/** Deleting an item keeps the transactions it already created. */
export async function deleteRecurring(user: AppUser, id: string) {
  const { error, count } = await getSupabaseServerClient().from("recurring_items").delete({ count: "exact" }).eq("id", id).eq("user_id", user.id);
  if (error) throw error;
  return (count ?? 0) > 0;
}

export type DueReminder = ReturnType<typeof toClient> & { currency: string };

/** Payments whose reminder window is open and that the user has not marked yet, oldest first. */
export async function listDueReminders(user: AppUser): Promise<DueReminder[]> {
  const supabase = getSupabaseServerClient();
  const today = todayInIstanbul();
  const [items, profile] = await Promise.all([
    supabase.from("recurring_items").select(columns).eq("user_id", user.id).eq("active", true)
      .not("reminder_days", "is", null).lte("next_date", addDaysTo(today, 7)).order("next_date"),
    supabase.from("users").select("currency").eq("id", user.id).single(),
  ]);
  if (isMissingSchemaError(items.error)) return [];
  if (items.error) throw items.error;
  if (profile.error) throw profile.error;
  const currency = (profile.data?.currency as string | undefined) ?? "TRY";
  return (items.data ?? [])
    .map((row) => toClient(row as Record<string, unknown>))
    .filter((item) => reminderIsDue(item.nextDate, item.reminderDays, today))
    .map((item) => ({ ...item, currency }));
}

/**
 * Marks the payment due on `date` as paid (records the transaction) or skipped,
 * and moves the item to its next date. `date` must be the item's current next
 * date, so a repeated or stale click cannot settle a payment twice.
 * Returns false when the item or that payment is not found.
 */
export async function settleRecurring(user: AppUser, id: string, date: string, paid: boolean): Promise<boolean> {
  const supabase = getSupabaseServerClient();
  const found = await supabase.from("recurring_items")
    .select("id, type, title, amount, category_id, account_id, frequency, interval_count, start_date, next_date, end_date, active")
    .eq("id", id).eq("user_id", user.id).maybeSingle();
  if (found.error) throw found.error;
  const item = found.data;
  if (!item || !item.active || item.next_date !== date) return false;
  if (paid) {
    const accountId = await payingAccount(user.id, item.account_id, await mainCurrency(user.id));
    const { error } = await supabase.from("transactions").upsert({
      user_id: user.id, owner_user_id: user.id, created_by_user_id: user.id,
      account_id: accountId, category_id: item.category_id, type: item.type,
      amount: item.amount, title: item.title, transaction_date: date, recurring_item_id: item.id,
    }, { onConflict: "recurring_item_id,transaction_date", ignoreDuplicates: true });
    if (error) throw error;
  }
  const next = afterSettling({ startDate: item.start_date, frequency: item.frequency as Frequency, interval: item.interval_count, endDate: item.end_date }, date);
  const { error, count } = await supabase.from("recurring_items")
    .update({ next_date: next.nextDate, active: !next.finished, updated_at: new Date().toISOString() }, { count: "exact" })
    .eq("id", id).eq("user_id", user.id).eq("next_date", date);
  if (error) throw error;
  return (count ?? 0) > 0;
}

function addDaysTo(date: string, days: number) {
  const value = new Date(`${date}T00:00:00Z`);
  value.setUTCDate(value.getUTCDate() + days);
  return value.toISOString().slice(0, 10);
}

export type FamilyUpcoming = { id: string; ownerUserId: string; title: string; amount: number; type: "income" | "expense"; frequency: Frequency; nextDate: string };

/**
 * Items family members chose to show to this group, due within `days` days.
 * Only accepted members of the group may read them.
 */
export async function listFamilyUpcoming(user: AppUser, familyGroupId: string, days = 31): Promise<FamilyUpcoming[]> {
  if (!await getAcceptedFamilyRole(user.id, familyGroupId)) throw new AccessError("Family group not found.", 404);
  const today = todayInIstanbul();
  const until = new Date(`${today}T00:00:00Z`);
  until.setUTCDate(until.getUTCDate() + days);
  const members = await getSupabaseServerClient().from("family_members").select("user_id").eq("family_group_id", familyGroupId).eq("invitation_status", "accepted");
  if (members.error) throw members.error;
  // Someone who left or was removed no longer shares anything.
  const memberIds = (members.data ?? []).flatMap((member) => member.user_id ? [member.user_id as string] : []);
  const { data, error } = await getSupabaseServerClient().from("recurring_items")
    .select("id, user_id, title, amount, type, frequency, next_date")
    .eq("shared_family_group_id", familyGroupId).in("user_id", memberIds).eq("active", true)
    .gte("next_date", today).lte("next_date", until.toISOString().slice(0, 10))
    .order("next_date");
  if (isMissingSchemaError(error)) return [];
  if (error) throw error;
  return (data ?? []).map((row) => ({
    id: row.id, ownerUserId: row.user_id, title: row.title, amount: Number(row.amount),
    type: row.type === "income" ? "income" : "expense", frequency: row.frequency as Frequency, nextDate: row.next_date,
  }));
}
