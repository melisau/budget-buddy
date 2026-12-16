import { NextResponse } from "next/server";
import { AccessError, requireAppUser } from "@/lib/auth/authorization";
import { accountBalance, type BalanceRow } from "@/lib/finance/account-balance";
import { toMoney } from "@/lib/finance/amount";
import { ADJUSTMENT_CATEGORIES, BALANCE_ADJUSTMENT_TITLE, balanceAdjustment, sameBalance } from "@/lib/finance/balance-adjustment";
import { todayInIstanbul } from "@/lib/notifications/rules";
import { fetchAllRows } from "@/lib/supabase/query";
import { getSupabaseServerClient } from "@/lib/supabase/server";

type Context = { params: Promise<{ accountId: string }> };

/**
 * Records the difference between the account's balance and what is really
 * left in it. The client sends the balance it showed; if that is no longer
 * the balance (another device, a double tap), nothing is saved.
 */
export async function POST(request: Request, context: Context) {
  try {
    const user = await requireAppUser(); const { accountId } = await context.params;
    const body = await request.json() as Record<string, unknown>;
    const actual = toMoney(body.actualBalance);
    const shown = body.expectedBalance === undefined ? undefined : toMoney(body.expectedBalance);
    if (body.actualBalance === null || body.actualBalance === "" || !Number.isFinite(actual) || (shown !== undefined && !Number.isFinite(shown))) return NextResponse.json({ error: "Check the remaining amount." }, { status: 400 });
    const supabase = getSupabaseServerClient();
    const [accountResult, rowsResult] = await Promise.all([
      supabase.from("accounts").select("id, initial_balance").eq("id", accountId).eq("user_id", user.id).is("archived_at", null).maybeSingle(),
      fetchAllRows<BalanceRow>(() => supabase.from("transactions").select("id, account_id, type, amount, transaction_date").eq("user_id", user.id).eq("account_id", accountId)),
    ]);
    if (accountResult.error || rowsResult.error) throw accountResult.error ?? rowsResult.error;
    if (!accountResult.data) throw new AccessError("Account not found.", 404);
    const today = todayInIstanbul();
    const current = accountBalance(accountId, Number(accountResult.data.initial_balance), rowsResult.data, today);
    if (shown !== undefined && !sameBalance(shown, current)) throw new AccessError("The account balance has changed. Check it and try again.", 409);
    const adjustment = balanceAdjustment(current, actual);
    if (!adjustment) return NextResponse.json({ adjustment: null, balance: actual });
    const { data: category, error: categoryError } = await supabase.from("categories")
      .upsert({ user_id: user.id, name: ADJUSTMENT_CATEGORIES[adjustment.type], type: adjustment.type }, { onConflict: "user_id,name,type" })
      .select("id").single();
    if (categoryError) throw categoryError;
    const { data, error } = await supabase.from("transactions").insert({
      user_id: user.id, owner_user_id: user.id, created_by_user_id: user.id, account_id: accountId, category_id: category.id,
      type: adjustment.type, amount: adjustment.amount, title: BALANCE_ADJUSTMENT_TITLE, transaction_date: today,
    }).select("id").single();
    if (error) throw error;
    return NextResponse.json({ adjustment: { id: data.id, ...adjustment }, balance: actual }, { status: 201 });
  } catch (error) {
    if (error instanceof AccessError) return NextResponse.json({ error: error.message }, { status: error.status });
    console.error("[accounts] balance adjustment failed", error);
    return NextResponse.json({ error: "Unable to adjust the balance." }, { status: 500 });
  }
}
