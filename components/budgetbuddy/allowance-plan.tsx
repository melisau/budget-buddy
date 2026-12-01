"use client";

import { useContext, useEffect, useState } from "react";
import { Pencil, PiggyBank } from "lucide-react";
import { toast } from "@/lib/toast";
import { AmountInput } from "@/components/ui/amount-input";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { RequiredMark } from "@/components/ui/required-mark";
import { LanguageContext } from "@/components/providers/language-provider";
import { localized, localeOf } from "@/lib/i18n/localized";

type Plan = { monthlyAmount: string; savingsPercent: string };
const monthlySavings = (plan: Plan) => (Number(plan.monthlyAmount) || 0) * (Number(plan.savingsPercent) || 0) / 100;

/** `onSavings` gets the saved plan's monthly savings (TRY). Pass a stable function. */
export function AllowancePlan({ onSavings }: { onSavings?: (amount: number) => void }) {
  const { language } = useContext(LanguageContext); const tr = language === "tr";
  const [monthlyAmount, setMonthlyAmount] = useState("");
  const [savingsPercent, setSavingsPercent] = useState("20");
  const [saved, setSaved] = useState<Plan | null>(null);
  const [editing, setEditing] = useState(false);
  const [busy, setBusy] = useState(false);
  useEffect(() => {
    let active = true;
    void fetch("/api/allowance", { cache: "no-store" }).then(async (response) => { if (!response.ok) throw new Error(); return await response.json() as { plan: { monthly_amount: number; savings_percent: number } | null }; }).then(({ plan }) => { if (active && plan) { const loaded = { monthlyAmount: String(plan.monthly_amount), savingsPercent: String(plan.savings_percent) }; setMonthlyAmount(loaded.monthlyAmount); setSavingsPercent(loaded.savingsPercent); setSaved(loaded); onSavings?.(monthlySavings(loaded)); } }).catch(() => { if (active) toast.error(tr ? "Gelir planı yüklenemedi." : localized("Unable to load allowance plan.")); });
    return () => { active = false; };
  }, [tr, onSavings]);
  const amount = Number(monthlyAmount) || 0;
  const savings = amount * (Number(savingsPercent) || 0) / 100;
  const format = (value: number) => new Intl.NumberFormat(localeOf(language), { style: "currency", currency: "TRY" }).format(value);
  async function save(event: React.FormEvent) {
    event.preventDefault(); if (!(amount > 0)) { toast.error(tr ? "Geçerli bir tutar gir." : localized("Enter a valid amount.")); return; } setBusy(true);
    try {
      const response = await fetch("/api/allowance", { method: "PUT", headers: { "Content-Type": "application/json" }, body: JSON.stringify({ monthlyAmount, savingsPercent }) });
      if (!response.ok) throw new Error();
      const plan = { monthlyAmount, savingsPercent }; setSaved(plan); setEditing(false); onSavings?.(monthlySavings(plan)); toast.success(tr ? "Kişisel gelir planın kaydedildi." : localized("Your private income plan was saved."));
    } catch { toast.error(tr ? "Gelir planı kaydedilemedi." : localized("Unable to save income plan.")); }
    finally { setBusy(false); }
  }
  const percentText = new Intl.NumberFormat(localeOf(language), { style: "percent", maximumFractionDigits: 2 }).format((Number(savingsPercent) || 0) / 100);
  function cancel() {
    if (saved) { setMonthlyAmount(saved.monthlyAmount); setSavingsPercent(saved.savingsPercent); }
    setEditing(false);
  }
  if (saved && !editing) return <article className="panel plan-summary"><span className="goal-icon"><PiggyBank aria-hidden="true" /></span><div><h3>{tr ? "Kişisel gelir planım" : localized("My income plan")} <small>{tr ? "Yalnızca sana özel" : localized("Private to you")}</small></h3><p>{tr ? "Gelir" : localized("Income")} {format(amount)} · {percentText} {tr ? "birikim" : localized("savings share")} · {tr ? "her ay birikime" : localized("save monthly")} <b>{format(savings)}</b> · {tr ? "kullanıma kalan" : localized("left to spend")} <b>{format(amount - savings)}</b></p></div><Button variant="secondary" size="sm" onClick={() => setEditing(true)}><Pencil />{tr ? "Düzenle" : localized("Edit")}</Button></article>;
  return <article className="panel mt-8 grid gap-4 md:grid-cols-[1fr_auto]"><div><h3 className="m-0 flex items-center gap-2 text-lg font-bold"><PiggyBank className="text-[var(--c-t-5267df)]" />{tr ? "Kişisel gelir planım" : localized("My income plan")}</h3><p className="mt-1 text-sm text-[var(--c-t-737c91)]">{tr ? "Aylık gelirinin ne kadarını biriktirmek istediğini belirle. Bu plan aile grubunla paylaşılmaz; banka hesabı eklemek gerekmez." : localized("Set aside part of your monthly income. This stays private; no bank account needed.")}</p></div>{saved && <span className="h-fit rounded-full bg-emerald-50 px-3 py-1 text-xs font-semibold text-emerald-700">{tr ? "Yalnızca sana özel" : localized("Private to you")}</span>}
    <form className="grid gap-3 sm:grid-cols-[1fr_1fr_auto] md:col-span-2" onSubmit={(event) => void save(event)}><label className="grid gap-1 text-sm font-semibold"><span className="field-label">{tr ? "Aylık gelir (₺)" : localized("Monthly income (₺)")}<RequiredMark /></span><AmountInput value={monthlyAmount} onValue={setMonthlyAmount} required /></label><label className="grid gap-1 text-sm font-semibold"><span className="field-label">{tr ? "Birikim payı (%)" : localized("Savings share (%)")}<RequiredMark /></span><Input type="number" min="0" max="100" step="1" value={savingsPercent} onChange={(event) => setSavingsPercent(event.target.value)} required /></label><div className="flex gap-2 self-end"><Button type="submit" disabled={busy || amount <= 0}>{busy ? "…" : tr ? "Planı kaydet" : localized("Save plan")}</Button>{saved && <Button type="button" variant="ghost" disabled={busy} onClick={cancel}>{tr ? "Vazgeç" : localized("Cancel")}</Button>}</div></form>
    {amount > 0 && <p className="m-0 rounded-xl bg-[var(--c-s-eef0ff)] p-3 text-sm md:col-span-2">{tr ? "Her ay birikime" : localized("Save monthly")} <b>{format(savings)}</b> · {tr ? "kullanıma kalan" : localized("left to spend")} <b>{format(amount - savings)}</b></p>}
  </article>;
}
