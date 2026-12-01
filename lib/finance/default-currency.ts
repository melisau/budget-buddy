import "server-only";
import { pickDefaultCurrency } from "@/lib/finance/default-currency-rule";
import { getSupabaseServerClient } from "@/lib/supabase/server";
import type { Currency } from "@/types/finance";

/** Call only with the ID of a verified user. */
export async function loadDefaultCurrency(userId: string): Promise<Currency> {
  const supabase = getSupabaseServerClient();
  const [profile, accounts] = await Promise.all([
    supabase.from("users").select("currency").eq("id", userId).single(),
    supabase.from("accounts").select("currency").eq("user_id", userId).is("archived_at", null).order("created_at").order("id"),
  ]);
  if (profile.error || accounts.error) throw profile.error ?? accounts.error;
  return pickDefaultCurrency(profile.data.currency as Currency, (accounts.data ?? []) as { currency: Currency }[]);
}
