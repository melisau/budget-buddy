"use client";

import { useContext, useEffect, useState } from "react";
import Link from "next/link";
import { LanguageContext, useT } from "@/components/providers/language-provider";
import { Button } from "@/components/ui/button";
import { Progress } from "@/components/ui/progress";
import { formatCurrency } from "@/lib/finance/currency";
import { localeOf } from "@/lib/i18n/localized";
import { useFinanceDataVersion } from "@/lib/finance/data-events";
import type { Currency } from "@/types/finance";


type Budget = { id: string; categoryName: string; limit: number; spent: number; usage: number; status: "safe" | "approaching" | "critical" | "exceeded" };
type Goal = { id: string; name: string; target_amount: number; current_amount: number; deadline: string | null };
type Tab = "budgets" | "goals";
const TAB_KEY = "budgetbuddy-dashboard-plans";

/** Dashboard card that shows either this month's budgets or the savings goals; the choice is remembered. */
export function PlansCard({ month }: { month: string }) {
  const t = useT();
  const { language } = useContext(LanguageContext);
  const version = useFinanceDataVersion();
  const [tab, setTab] = useState<Tab>("budgets");
  const [budgets, setBudgets] = useState<{ items: Budget[]; currency: Currency } | null>(null);
  const [goals, setGoals] = useState<{ items: Goal[]; currency: Currency } | null>(null);
  const [failed, setFailed] = useState(false);

  useEffect(() => {
    const timer = window.setTimeout(() => {
      try { const saved = window.localStorage.getItem(TAB_KEY); if (saved === "budgets" || saved === "goals") setTab(saved); } catch { /* storage may be blocked */ }
    }, 0);
    return () => window.clearTimeout(timer);
  }, []);

  useEffect(() => {
    const controller = new AbortController();
    const load = async () => {
      try {
        if (tab === "budgets") {
          const response = await fetch(`/api/budgets?month=${month}`, { cache: "no-store", signal: controller.signal });
          if (!response.ok) throw new Error();
          const data = await response.json() as { budgets: Budget[]; currency: Currency };
          setBudgets({ items: data.budgets, currency: data.currency });
        } else {
          const response = await fetch("/api/goals", { cache: "no-store", signal: controller.signal });
          if (!response.ok) throw new Error();
          const data = await response.json() as { goals: Goal[]; currency: Currency };
          setGoals({ items: data.goals, currency: data.currency });
        }
        setFailed(false);
      } catch (error) { if (!(error instanceof DOMException && error.name === "AbortError")) setFailed(true); }
    };
    void load();
    return () => controller.abort();
  }, [tab, month, version]);

  const choose = (next: Tab) => { setTab(next); try { window.localStorage.setItem(TAB_KEY, next); } catch { /* ignore */ } };
  const money = (value: number, currency: Currency) => formatCurrency(value, currency, language);
  const share = (value: number) => new Intl.NumberFormat(localeOf(language), { style: "percent", maximumFractionDigits: 0 }).format(value / 100);
  const loaded = tab === "budgets" ? budgets : goals;

  return <article className="panel dashboard-plans">
    <div className="panel-head">
      <div><h3>{tab === "budgets" ? (t("Budgets")) : (t("Goals"))}</h3><p>{tab === "budgets" ? (t("Your spending limits this month")) : (t("What you are saving for"))}</p></div>
      <div className="plans-switch" role="tablist" aria-label={t("Show")}>
        {(["budgets", "goals"] as const).map((id) => <button type="button" role="tab" key={id} aria-selected={tab === id} className={tab === id ? "active" : ""} onClick={() => choose(id)}>{id === "budgets" ? (t("Budgets")) : (t("Goals"))}</button>)}
      </div>
    </div>
    {failed ? <p className="plans-note">{t("Unable to load.")}</p>
      : !loaded ? <p className="plans-note" role="status">{t("Loading…")}</p>
      : tab === "budgets" ? (budgets!.items.length
        ? budgets!.items.slice(0, 4).map((budget) => <div className="plans-row" key={budget.id}><div><b>{t(budget.categoryName)}</b><span>{money(budget.spent, budgets!.currency)} / {money(budget.limit, budgets!.currency)}</span></div><Progress value={Math.min(100, budget.usage)} className={budget.status} /></div>)
        : <div className="plans-empty"><p>{t("No budgets this month.")}</p><Button asChild variant="outline"><Link href="/budgets">{t("Create a budget")}</Link></Button></div>)
      : (goals!.items.length
        ? goals!.items.slice(0, 4).map((goal) => { const percent = goal.target_amount > 0 ? Math.min(100, Math.round((Number(goal.current_amount) / Number(goal.target_amount)) * 100)) : 0; return <div className="plans-row" key={goal.id}><div><b>{goal.name}</b><span>{money(Number(goal.current_amount), goals!.currency)} / {money(Number(goal.target_amount), goals!.currency)} · {share(percent)}</span></div><Progress value={percent} /></div>; })
        : <div className="plans-empty"><p>{t("No goals yet.")}</p><Button asChild variant="outline"><Link href="/goals">{t("Create a goal")}</Link></Button></div>)}
    {Boolean(loaded?.items.length) && <Link className="plans-more" href={tab === "budgets" ? "/budgets" : "/goals"}>{t("View all")}</Link>}
  </article>;
}
