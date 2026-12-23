"use client";
import { transferTitle } from "@/lib/finance/transfer-title";

import { apiErrorText } from "@/lib/i18n/api-errors";
import Link from "next/link";

import { useContext, useEffect, useMemo, useState, type ReactNode } from "react";

import { useFinanceDataVersion } from "@/lib/finance/data-events";

import { ArrowDownLeft, ArrowUpRight, ChevronLeft, ChevronRight, WalletCards } from "lucide-react";
import { EventRepeat, Insights, NorthEast, PieChartOutline, SavingsOutlined, SouthWest, TrackChanges } from "@/components/brand/material-icons";
import { FitText } from "@/components/budgetbuddy/fit-text";

import { CashFlowChart } from "@/components/dashboard/cash-flow-chart";

import { DashboardSkeleton } from "@/components/dashboard/dashboard-skeleton";

import { SavingsJarIcon } from "@/components/budgetbuddy/savings-jar-icon";

import { DashboardViewControls, type DashboardView } from "@/components/dashboard/dashboard-view-controls";

import { formatCurrency } from "@/lib/finance/currency";

import type { Navigate } from "@/components/budgetbuddy/view-types";

import { LanguageContext, useT } from "@/components/providers/language-provider";

import type { Currency } from "@/types/finance";
import { PlansCard } from "@/components/dashboard/plans-card";
import { localized } from "@/lib/i18n/localized";

type DashboardData = {

  hasGoals: boolean;

  filters: { month: string; scope: string; accountId: string; currency: Currency; defaultCurrency?: Currency; accounts: { id: string; name: string; currency: Currency }[]; familyGroups: { id: string; name: string }[]; currencies: Currency[] };

  summary: { balance: number; income: number; expenses: number; savingsRate: number };

  categories: { name: string; value: number }[];

  recent: { id: string; title: string; type: "income" | "expense"; amount: number; transaction_date: string; category: { name: string } | { name: string }[] | null }[];

  cashFlow: { month: string; income: number; expense: number }[];
  /** Every day of the selected month; missing while an older server answers. */
  dailyFlow?: { date: string; income: number; expense: number; count?: number }[];

};

const Stat = ({ name, value, icon }: { name: string; value: string; icon: ReactNode }) => (

  <article className="stat"><i aria-hidden="true">{icon}</i><span>{name}</span><strong>{value}</strong></article>

);

/** The four shortcuts under the balance card on phones, in the mobile app's order. */
const shortcuts = [
  ["budgets", "Budgets", PieChartOutline],
  ["goals", "Goals", TrackChanges],
  ["recurring", "Payments", EventRepeat],
  ["analytics", "Analysis", Insights],
] as const;

const currentMonth = new Intl.DateTimeFormat("en-CA", { year: "numeric", month: "2-digit", timeZone: "Europe/Istanbul" }).format(new Date());

export function DashboardScreen({ go }: { go: Navigate }) {

  const t = useT();

  const { language } = useContext(LanguageContext);

  const [view, setView] = useState<Omit<DashboardView, "currency"> & { currency: Currency | "" }>({ month: currentMonth, scope: "personal", accountId: "all", currency: "" });

  const { month, scope, accountId, currency } = view;

  const [data, setData] = useState<DashboardData | null>(null);
  const [flowRange, setFlowRange] = useState<"1" | "6">("1");

  const [error, setError] = useState("");

  const [loading, setLoading] = useState(true);

  const dataVersion = useFinanceDataVersion();

  const locale = t("en-US");

  const months = useMemo(() => Array.from({ length: 18 }, (_, index) => { const [year, number] = currentMonth.split("-").map(Number); const date = new Date(Date.UTC(year, number - 1 - index, 1)); return { value: `${date.getUTCFullYear()}-${String(date.getUTCMonth() + 1).padStart(2, "0")}`, label: new Intl.DateTimeFormat(locale, { month: "long", year: "numeric", timeZone: "UTC" }).format(date) }; }), [locale]);

  useEffect(() => {

    const controller = new AbortController();

    const params = new URLSearchParams({ month, scope, account: accountId });
      // Empty until one is chosen: the server starts with the user's currency.
      if (currency) params.set("currency", currency);

    void fetch(`/api/dashboard?${params}`, { cache: "no-store", signal: controller.signal }).then(async (response) => {

      const payload = await response.json() as DashboardData & { error?: string };

      if (!response.ok) throw new Error(payload.error);

      if (controller.signal.aborted) return;

      setError("");

      setData(payload);

      if (payload.filters.accountId !== accountId || (currency && payload.filters.currency !== currency)) {

        setView((previous) => ({ ...previous, accountId: payload.filters.accountId, currency: previous.currency && payload.filters.currency }));

      }

    }).catch((reason) => { if (!(reason instanceof DOMException && reason.name === "AbortError")) setError(apiErrorText(reason instanceof Error ? reason.message : "Unable to load your dashboard.")); }).finally(() => { if (!controller.signal.aborted) setLoading(false); });

    return () => controller.abort();

  }, [accountId, currency, dataVersion, month, scope]);

  if (loading && !data) return <DashboardSkeleton />;

  const shownCurrency = data?.filters.currency ?? (currency || "TRY");

  const money = (amount: number) => formatCurrency(amount, shownCurrency);

  const monthLabel = months.find((item) => item.value === month)?.label ?? month;

  const daily = flowRange === "1" && Boolean(data?.dailyFlow);
  const shortDay = (value: string) => new Intl.DateTimeFormat(locale, { day: "numeric", month: "short", timeZone: "UTC" }).format(new Date(`${value}T00:00:00Z`));
  const chartData = daily
    ? (data?.dailyFlow ?? []).map((item) => ({ key: item.date, income: item.income, expense: item.expense, count: item.count, short: shortDay(item.date), label: (Number(item.date.slice(8)) - 1) % 7 === 0 ? shortDay(item.date) : "", title: new Intl.DateTimeFormat(locale, { day: "numeric", month: "long", timeZone: "UTC" }).format(new Date(`${item.date}T00:00:00Z`)) }))
    : (data?.cashFlow ?? []).map((item) => { const date = new Date(`${item.month}-01T00:00:00Z`); const label = new Intl.DateTimeFormat(locale, { month: "short", timeZone: "UTC" }).format(date); return { key: item.month, income: item.income, expense: item.expense, short: label, label, title: new Intl.DateTimeFormat(locale, { month: "long", year: "numeric", timeZone: "UTC" }).format(date) }; });
  const flowFrom = data?.cashFlow[0] ? new Intl.DateTimeFormat(locale, { month: "long", timeZone: "UTC" }).format(new Date(`${data.cashFlow[0].month}-01T00:00:00Z`)) : "";
  const tr = language === "tr";
  const flowText = daily ? (t("day by day")) : `${flowFrom} – ${monthLabel}`;
  const monthIndex = months.findIndex((item) => item.value === view.month);
  const pickMonth = (next: string) => { setLoading(true); setView({ ...view, month: next }); };
  // Like the app: no rate while there is no income to save from.
  const savedShare = (data?.summary.income ?? 0) > 0 ? new Intl.NumberFormat(locale, { style: "percent", maximumFractionDigits: 0 }).format((data?.summary.savingsRate ?? 0) / 100) : "—";
  const recentDate = (date: string) => new Intl.DateTimeFormat(locale, { day: "numeric", month: "short", year: "numeric", timeZone: "UTC" }).format(new Date(`${date}T00:00:00Z`));
  const expenseTotal = data?.summary.expenses ?? 0;

  const viewControls = <DashboardViewControls view={{ ...view, currency: shownCurrency }} onChange={(next) => { if (next.month !== month || next.scope !== scope || next.accountId !== accountId || next.currency !== shownCurrency) { setLoading(true); setView(next); } }} filters={data?.filters} months={months} />;
  // On phones the filter sits in the balance card and names its choice only when it is not the default view.
  const customView = month !== currentMonth || scope !== "personal" || accountId !== "all" || (data?.filters.defaultCurrency !== undefined && shownCurrency !== data.filters.defaultCurrency);
  // The mobile app's wording above the cash flow chart.
  const flowNote = daily ? (month === currentMonth ? t("This month, day by day") : `${monthLabel}, ${t("day by day")}`) : t("Last 6 months");

  return <>
    <h2 className="dashboard-page-heading">{t("Dashboard")}</h2>

    {data && !data.hasGoals && data.filters.accounts.length === 0 && data.recent.length === 0 && <div className="mb-5 rounded-2xl bg-gradient-to-r from-[var(--c-s-172340)] to-[var(--c-s-344d99)] p-6 text-white sm:p-8"><span className="text-xs font-bold uppercase tracking-widest text-[var(--c-t-b9c5ff)]">{t("First step")}</span><h2 className="mt-2 text-2xl font-bold">{t("Start with your first goal")}</h2><p className="mt-2 max-w-xl text-sm leading-6 text-[var(--c-t-d7dff3)]">{t("No bank account or past spending required. Pick a goal and start tracking progress.")}</p><Link href="/goals?create=1" className="mt-5 inline-flex rounded-xl bg-[var(--c-s-ffffff)] px-5 py-2.5 text-sm font-bold text-[var(--c-t-263b8f)] hover:bg-[var(--c-s-eef0ff)]">{t("Create my goal")}</Link></div>}

    <div className="view-controls-main">{viewControls}</div>

    {error && <p className="form-error" role="alert">{error}</p>}

    <div className={`dashboard-results ${loading ? "loading" : ""}`} aria-busy={loading} aria-live="polite">

      {/* Phones: one balance card and four shortcuts, as in the mobile app. Wider screens keep the four stat cards below. */}
      <section className={`dash-hero ${customView ? "custom-view" : ""}`} aria-label={t("Summary")}>
        <div className="dash-hero-top"><span>{t("Total balance")}</span>{viewControls}</div>
        <FitText className="dash-hero-balance">{money(data?.summary.balance ?? 0)}</FitText>
        <div>
          <p><span><SouthWest />{t("Monthly income")}</span><FitText>{money(data?.summary.income ?? 0)}</FitText></p>
          <p><span><NorthEast />{t("Monthly expenses")}</span><FitText>{money(data?.summary.expenses ?? 0)}</FitText></p>
          <p><span><SavingsOutlined />{t("Savings share")}</span><FitText>{savedShare}</FitText></p>
        </div>
      </section>

      <nav className="dash-shortcuts" aria-label={t("Quick access")}>
        {shortcuts.map(([target, label, Icon]) => <button type="button" key={target} onClick={() => go(target)}><Icon aria-hidden="true" /><span>{t(label)}</span></button>)}
      </nav>

      <div className="stats">

        <Stat name={t("Total balance")} value={money(data?.summary.balance ?? 0)} icon={<WalletCards />} />

        <Stat name={t("Monthly income")} value={money(data?.summary.income ?? 0)} icon={<ArrowDownLeft />} />

        <Stat name={t("Monthly expenses")} value={money(data?.summary.expenses ?? 0)} icon={<ArrowUpRight />} />

        <Stat name={t("Savings rate")} value={savedShare} icon={<SavingsJarIcon />} />

      </div>

      <div className="dash">

        <article className="panel dashboard-cashflow"><div className="panel-head"><div><h3>{t("Cash flow")}</h3><p className="flow-note-desktop">{t("Income and expenses")} · {flowText}</p><p className="flow-note-mobile">{flowNote}</p></div><div className="cashflow-controls"><div className="cashflow-month"><button type="button" disabled={monthIndex < 0 || monthIndex >= months.length - 1} aria-label={t("Previous month")} onClick={() => pickMonth(months[monthIndex + 1].value)}><ChevronLeft aria-hidden="true" /></button><b aria-live="polite">{monthLabel}</b><button type="button" disabled={monthIndex <= 0} aria-label={t("Next month")} onClick={() => pickMonth(months[monthIndex - 1].value)}><ChevronRight aria-hidden="true" /></button></div><div className="segmented small" role="group" aria-label={t("Chart period")}>{(["1", "6"] as const).map((value) => <button type="button" key={value} aria-pressed={flowRange === value} onClick={() => setFlowRange(value)}>{tr ? `${value} ay` : value === "1" ? localized("1 month") : localized("6 months")}</button>)}</div></div></div><CashFlowChart data={chartData} locale={locale} money={money} names={{ title: t("Cash flow"), note: flowNote, income: t("Income"), expense: t("Expense"), net: t("Net"), count: t("Entries"), amount: t("Amount"), compressed: t("The scale is compressed so small amounts stay visible. Tap or hover over a day to see the exact amount.") }} ariaLabel={tr ? `${flowText} gelir ve gider grafiği` : `${localized("Income and expenses chart")}, ${flowText}`} /><ul className="sr-only">{chartData.filter((item) => !daily || item.income || item.expense).map((item) => <li key={item.key}>{transferTitle(item.title, language)}: {t("Income")} {money(item.income)}, {t("Expenses")} {money(item.expense)}</li>)}</ul></article><PlansCard month={view.month} />

        <article className="panel dashboard-categories"><div className="panel-head"><div><h3><span className="desktop-text">{t("Spending by category")}</span><span className="mobile-text">{t("Where it went this month")}</span></h3><p><span className="desktop-text">{monthLabel}</span><span className="mobile-text">{t("Top spending categories")}</span></p></div></div><div className="live-list">{data?.categories.length ? data.categories.map((item, index) => <div key={item.name}><i style={{ background: ["#5267df", "#249779", "#f18470", "#d7a33c"][index % 4] }} />{t(item.name)}<span className="category-share" aria-hidden="true"><span style={{ width: `${expenseTotal > 0 ? Math.min(100, (item.value / expenseTotal) * 100) : 0}%` }} /></span><b>{money(item.value)}</b></div>) : <p>{t("No expenses this month.")}</p>}</div></article>

        <article className="panel dashboard-recent"><div className="panel-head"><div><h3>{t("Recent transactions")}</h3><p>{monthLabel}</p></div><button type="button" onClick={() => go("transactions")}>{t("View all")}</button></div><div className="live-list">{data?.recent.length ? data.recent.map((item) => { const category = Array.isArray(item.category) ? item.category[0] : item.category; return <div key={item.id}><i className={`tx-icon ${item.type}`} aria-hidden="true">{item.type === "income" ? <SouthWest /> : <NorthEast />}</i><span><b>{transferTitle(item.title, language)}</b><small>{t(category?.name ?? "Uncategorized")} · {recentDate(item.transaction_date)}</small></span><b className={item.type === "income" ? "pos" : "neg"}>{item.type === "income" ? "+" : "−"}{money(item.amount)}</b></div>; }) : <p>{t("No transactions match these filters.")}</p>}</div></article>

      </div>

    </div>

  </>;

}
