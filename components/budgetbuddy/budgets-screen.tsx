"use client";

import { useCallback, useContext, useEffect, useState } from "react";
import { ChevronLeft, ChevronRight, CopyPlus, Ellipsis, Pencil, PiggyBank, Plus, Trash2 } from "lucide-react";
import { toast } from "sonner";
import { useFinanceDataVersion } from "@/lib/finance/data-events";
import { LanguageContext, useT } from "@/components/providers/language-provider";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Dialog, DialogContent, DialogDescription, DialogHeader, DialogTitle } from "@/components/ui/dialog";
import { DropdownMenu, DropdownMenuContent, DropdownMenuItem, DropdownMenuSeparator, DropdownMenuTrigger } from "@/components/ui/dropdown-menu";
import { AlertDialog, AlertDialogAction, AlertDialogCancel, AlertDialogContent, AlertDialogDescription, AlertDialogFooter, AlertDialogHeader, AlertDialogTitle } from "@/components/ui/alert-dialog";
import { BudgetBar } from "@/components/budgetbuddy/budget-bar";
import { CategoryIcon } from "@/components/budgetbuddy/category-icon";
import { PlansTabs } from "@/components/budgetbuddy/plans-tabs";
import { TotalBudgetCard } from "@/components/budgetbuddy/total-budget-card";
import { RequiredMark } from "@/components/ui/required-mark";
import { budgetPace, shiftMonth } from "@/lib/finance/budget-pace";
import { formatCurrency } from "@/lib/finance/currency";
import type { Currency } from "@/types/finance";
import { germanOr, localeOf, localized } from "@/lib/i18n/localized";

type Category = { id: string; name: string };
type Budget = { id: string; categoryId: string; categoryName: string; limit: number; spent: number; remaining: number; usage: number; status: "safe" | "approaching" | "critical" | "exceeded"; startDate: string; endDate: string | null };
type Data = { budgets: Budget[]; categories: Category[]; currency: Currency };
type Form = { budget: Budget | null; categoryId: string; amount: string };
const statusText: Record<Budget["status"], string> = { safe: "On track", approaching: "Approaching limit", critical: "Nearly used", exceeded: "Limit exceeded" };
const todayLocal = () => new Intl.DateTimeFormat("en-CA", { timeZone: "Europe/Istanbul" }).format(new Date());

async function fetchBudgets(month: string): Promise<Data> {
  const response = await fetch(`/api/budgets?month=${month}`, { cache: "no-store" });
  const payload = await response.json() as Partial<Data> & { error?: string };
  if (!response.ok) throw new Error(payload.error);
  return { budgets: payload.budgets ?? [], categories: payload.categories ?? [], currency: payload.currency ?? "TRY" };
}

export function BudgetsScreen() {
  const t = useT(); const { language } = useContext(LanguageContext); const tr = language === "tr";
  const today = todayLocal();
  const [month, setMonth] = useState(() => todayLocal().slice(0, 7));
  const [data, setData] = useState<Data | null>(null);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState(false);
  const [busy, setBusy] = useState(false);
  const [form, setForm] = useState<Form | null>(null);
  const [deleting, setDeleting] = useState<Budget | null>(null);

  const load = useCallback(async () => {
    setLoading(true);
    try { setData(await fetchBudgets(month)); setError(false); }
    catch { setError(true); }
    finally { setLoading(false); }
  }, [month]);
  const dataVersion = useFinanceDataVersion();
  useEffect(() => { const timer = window.setTimeout(() => void load(), 0); return () => window.clearTimeout(timer); }, [dataVersion, load]);

  const money = (value: number) => formatCurrency(value, data?.currency ?? "TRY", language);
  const monthText = (value: string) => new Intl.DateTimeFormat(localeOf(language), { month: "long", year: "numeric", timeZone: "UTC" }).format(new Date(`${value}-01T00:00:00Z`));
  const percent = (value: number) => new Intl.NumberFormat(localeOf(language), { style: "percent", maximumFractionDigits: 0 }).format(value / 100);
  const budgets = [...(data?.budgets ?? [])].sort((a, b) => b.usage - a.usage);
  const limit = budgets.reduce((sum, budget) => sum + budget.limit, 0);
  const spent = budgets.reduce((sum, budget) => sum + budget.spent, 0);
  const over = budgets.filter((budget) => budget.status === "exceeded").length;
  const overall = budgetPace(limit, spent, month, today);
  const free = (data?.categories ?? []).filter((category) => !budgets.some((budget) => budget.categoryId === category.id));

  async function save(event: React.FormEvent) {
    event.preventDefault();
    if (!form) return;
    setBusy(true);
    try {
      const response = await fetch(form.budget ? `/api/budgets/${form.budget.id}` : "/api/budgets", { method: form.budget ? "PATCH" : "POST", headers: { "Content-Type": "application/json" }, body: JSON.stringify({ categoryId: form.categoryId, amountLimit: form.amount, month }) });
      if (!response.ok) throw new Error();
      toast.success(form.budget ? (tr ? "Bütçe güncellendi." : localized("Budget updated.")) : (tr ? "Bütçe oluşturuldu." : localized("Budget created.")));
      setForm(null); await load();
    } catch { toast.error(tr ? "Bütçe kaydedilemedi. Alanları kontrol edip tekrar deneyin." : localized("Unable to save the budget. Check the fields and try again.")); }
    finally { setBusy(false); }
  }
  async function remove() {
    if (!deleting) return;
    try {
      const response = await fetch(`/api/budgets/${deleting.id}`, { method: "DELETE" });
      if (!response.ok) throw new Error();
      toast.success(tr ? "Bütçe silindi." : localized("Budget deleted.")); setDeleting(null); await load();
    } catch { toast.error(tr ? "Bütçe silinemedi. Lütfen tekrar deneyin." : localized("Unable to delete the budget. Please try again.")); }
  }
  /** Creates this month's budgets from the previous month's limits. */
  async function copyPrevious() {
    setBusy(true);
    try {
      const previous = await fetchBudgets(shiftMonth(month, -1));
      if (!previous.budgets.length) { toast.error(tr ? "Önceki ayda bütçe yok." : localized("There are no budgets in the previous month.")); return; }
      let failed = 0;
      for (const budget of previous.budgets) {
        const response = await fetch("/api/budgets", { method: "POST", headers: { "Content-Type": "application/json" }, body: JSON.stringify({ categoryId: budget.categoryId, amountLimit: budget.limit, month }) });
        if (!response.ok && response.status !== 409) failed += 1;
      }
      await load();
      if (failed) toast.error(tr ? "Bazı bütçeler kopyalanamadı." : localized("Some budgets could not be copied."));
      else toast.success(tr ? "Önceki ayın bütçeleri kopyalandı." : localized("Previous month's budgets copied."));
    } catch { toast.error(tr ? "Bütçeler kopyalanamadı." : localized("Unable to copy budgets.")); }
    finally { setBusy(false); }
  }
  const openNew = () => setForm({ budget: null, categoryId: "", amount: "" });

  return <div className="budgets-page">
    <div className="budgets-top">
      <PlansTabs active="budgets" />
      <div className="month-nav"><button type="button" aria-label={tr ? "Önceki ay" : localized("Previous month")} onClick={() => setMonth(shiftMonth(month, -1))}><ChevronLeft /></button><b aria-live="polite">{monthText(month)}</b><button type="button" aria-label={tr ? "Sonraki ay" : localized("Next month")} onClick={() => setMonth(shiftMonth(month, 1))}><ChevronRight /></button></div>
    </div>
    <TotalBudgetCard key={month} month={month} />

    <div className="page-head"><div><h2>{tr ? "Kategori bütçeleri" : localized("Category budgets")}</h2><p>{tr ? "Harcama sınırı: bu ay bir kategoride en fazla ne kadar harcayacağın." : localized("Spending limit: the most you will spend in a category this month.")}</p></div><Button disabled={!data} onClick={openNew}><Plus />{t("Create budget")}</Button></div>
    {error && <p className="form-error" role="alert">{tr ? "Bütçeler yüklenemedi. Lütfen tekrar deneyin." : localized("Unable to load budgets. Please try again.")}</p>}
    {!data ? (loading ? <div className="panel" role="status">{t("Loading budgets…")}</div> : null) : budgets.length === 0
      ? <div className="panel empty-accounts"><PiggyBank /><h3>{tr ? `${monthText(month)} için bütçe yok` : germanOr(`Keine Budgets für ${monthText(month)}`, `No budgets for ${monthText(month)}`)}</h3><p>{tr ? "Market, ulaşım gibi kategorilere aylık sınır koy; yaklaşınca haber verelim." : localized("Set monthly limits for categories such as groceries or transport; we tell you when you get close.")}</p><div className="flex flex-wrap justify-center gap-2"><Button onClick={openNew}><Plus />{t("Create budget")}</Button><Button variant="outline" disabled={busy} onClick={() => void copyPrevious()}><CopyPlus />{tr ? "Önceki ayı kopyala" : localized("Copy previous month")}</Button></div></div>
      : <div className={loading ? "opacity-60" : ""} aria-busy={loading}>
        <div className="budget-kpis">
          <div className="panel"><span>{tr ? "Toplam sınır" : localized("Total limit")}</span><strong>{money(limit)}</strong><small>{tr ? `${budgets.length} kategori` : germanOr(budgets.length === 1 ? "1 Kategorie" : `${budgets.length} Kategorien`, budgets.length === 1 ? "1 category" : `${budgets.length} categories`)}</small></div>
          <div className="panel"><span>{tr ? "Harcanan" : localized("Spent")}</span><strong>{money(spent)}</strong><small>{tr ? `${percent(limit ? spent / limit * 100 : 0)} kullanıldı` : germanOr(`${percent(limit ? spent / limit * 100 : 0)} genutzt`, `${percent(limit ? spent / limit * 100 : 0)} used`)}</small></div>
          <div className="panel"><span>{spent > limit ? (tr ? "Aşılan" : localized("Over")) : (tr ? "Kalan" : localized("Left"))}</span><strong className={spent > limit ? "over" : ""}>{money(Math.abs(limit - spent))}</strong><small>{over > 0 ? (tr ? `${over} kategoride sınır aşıldı` : germanOr(`${over} Kategorien über dem Limit`, `${over} ${over === 1 ? "category" : "categories"} over the limit`)) : overall.perDay !== null && month === today.slice(0, 7) ? (tr ? `Günde ${money(overall.perDay)} harcayabilirsin` : germanOr(`${money(overall.perDay)} pro Tag möglich`, `${money(overall.perDay)} a day available`)) : (tr ? "Tüm kategoriler sınırın içinde" : localized("All categories are within their limits"))}</small></div>
        </div>
        <ul className="panel budget-list">{budgets.map((budget) => {
          const pace = budgetPace(budget.limit, budget.spent, month, today);
          const ahead = budget.status === "safe" && pace.ahead;
          return <li key={budget.id}>
            <span className={`budget-icon ${budget.status}`}><CategoryIcon name={budget.categoryName} /></span>
            <div className="budget-main">
              <div><b>{t(budget.categoryName)}</b><span className="budget-sum"><strong>{money(budget.spent)}</strong> / {money(budget.limit)}</span></div>
              <BudgetBar usage={budget.usage} status={budget.status} elapsed={month === today.slice(0, 7) ? pace.elapsed : null} label={`${t(budget.categoryName)}: ${percent(budget.usage)}`} />
              <small><span className={`budget-state ${ahead ? "approaching" : budget.status}`}>{percent(budget.usage)} · {ahead ? (tr ? "Hızlı gidiyor" : localized("Going fast")) : t(statusText[budget.status])}</span><span>{budget.remaining >= 0 ? (tr ? `${money(budget.remaining)} kaldı` : germanOr(`${money(budget.remaining)} übrig`, `${money(budget.remaining)} left`)) : (tr ? `${money(-budget.remaining)} aşıldı` : germanOr(`${money(-budget.remaining)} überschritten`, `${money(-budget.remaining)} over`))}</span></small>
            </div>
            <DropdownMenu>
              <DropdownMenuTrigger asChild><Button variant="ghost" size="icon" aria-label={`${t(budget.categoryName)}: ${tr ? "seçenekler" : localized("options")}`}><Ellipsis /></Button></DropdownMenuTrigger>
              <DropdownMenuContent align="end"><DropdownMenuItem onSelect={() => setForm({ budget, categoryId: budget.categoryId, amount: String(budget.limit) })}><Pencil />{t("Edit")}</DropdownMenuItem><DropdownMenuSeparator /><DropdownMenuItem variant="destructive" onSelect={() => setDeleting(budget)}><Trash2 />{t("Delete")}</DropdownMenuItem></DropdownMenuContent>
            </DropdownMenu>
          </li>;
        })}</ul>
        {month === today.slice(0, 7) && <p className="budget-hint">{tr ? "Çubuktaki ince çizgi ayın neresinde olduğunu gösterir." : localized("The thin line on a bar shows how far the month has gone.")}</p>}
      </div>}

    <Dialog open={form !== null} onOpenChange={(open) => { if (!open) setForm(null); }}><DialogContent>
      <DialogHeader><DialogTitle>{form?.budget ? (tr ? "Bütçeyi düzenle" : localized("Edit budget")) : t("Create budget")}</DialogTitle><DialogDescription>{monthText(month)}</DialogDescription></DialogHeader>
      {form && <form className="grid gap-4" onSubmit={(event) => void save(event)}>
        <div className="grid gap-2"><span className="field-label text-sm font-semibold">{t("Category")}<RequiredMark /></span>
          {form.budget ? <span className="budget-fixed"><CategoryIcon name={form.budget.categoryName} />{t(form.budget.categoryName)}</span>
            : <div className="budget-choices" role="group" aria-label={t("Category")}>{free.map((category) => <button type="button" key={category.id} aria-pressed={form.categoryId === category.id} onClick={() => setForm({ ...form, categoryId: category.id })}><CategoryIcon name={category.name} />{t(category.name)}</button>)}</div>}
        </div>
        <label className="grid gap-1 text-sm font-semibold"><span className="field-label">{t("Monthly limit")}<RequiredMark /></span><Input type="number" inputMode="decimal" min="0.01" step="0.01" required value={form.amount} onChange={(event) => setForm({ ...form, amount: event.target.value })} /></label>
        <Button type="submit" disabled={busy || !form.categoryId || !(Number(form.amount) > 0)}>{busy ? t("Saving…") : form.budget ? t("Save changes") : t("Create budget")}</Button>
      </form>}
    </DialogContent></Dialog>
    <AlertDialog open={deleting !== null} onOpenChange={(open) => { if (!open) setDeleting(null); }}><AlertDialogContent><AlertDialogHeader><AlertDialogTitle>{tr ? "Bu bütçe silinsin mi?" : localized("Delete this budget?")}</AlertDialogTitle><AlertDialogDescription>{tr ? "Harcama geçmişi korunur, yalnızca aylık limit kaldırılır." : localized("Its spending history remains, but this monthly limit will be removed.")}</AlertDialogDescription></AlertDialogHeader><AlertDialogFooter><AlertDialogCancel>{t("Cancel")}</AlertDialogCancel><AlertDialogAction onClick={() => void remove()}>{t("Delete")}</AlertDialogAction></AlertDialogFooter></AlertDialogContent></AlertDialog>
  </div>;
}
