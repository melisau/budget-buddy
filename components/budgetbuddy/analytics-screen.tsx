"use client";

import { useContext, useEffect, useState } from "react";
import { ArrowDownLeft, ArrowDownRight, ArrowUpRight, ChevronLeft, ChevronRight, PiggyBank, Wallet } from "lucide-react";
import { useFinanceDataVersion } from "@/lib/finance/data-events";
import { LanguageContext, useT } from "@/components/providers/language-provider";
import { CategoryBars, ChartLegend, FlowChart, PaceChart, WeekdayBars, type FlowShow } from "@/components/budgetbuddy/analytics-charts";
import { ZoomableChart, type ZoomChart } from "@/components/dashboard/chart-zoom";
import { formatCurrency } from "@/lib/finance/currency";
import type { AnalyticsOverview } from "@/lib/finance/analytics-overview";
import type { Series } from "@/lib/finance/analytics-series";
import { categoryDisplayName } from "@/lib/finance/category-names";
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from "@/components/ui/select";
import { Progress } from "@/components/ui/progress";
import type { Currency } from "@/types/finance";
import { germanOr, localeOf, localized, fill } from "@/lib/i18n/localized";

type Budget = { id: string; categoryName: string; spent: number; limit: number; usage: number; status: "safe" | "approaching" | "critical" | "exceeded" };
type AnalyticsData = {
  filters: { month: string; period: number; scope: string; accountId: string; currency: Currency; budgetCurrency: Currency; accounts: { id: string; name: string; currency: Currency }[]; familyGroups: { id: string; name: string }[]; currencies: Currency[] };
  series: Series; overview: AnalyticsOverview; budgets: Budget[];
};
const PERIODS = ["1", "3", "6", "12"] as const;
const CATEGORY_LIMIT = 6;
const currentMonth = () => new Intl.DateTimeFormat("en-CA", { year: "numeric", month: "2-digit", timeZone: "Europe/Istanbul" }).format(new Date());
const statusClass = { safe: "green", approaching: "amber", critical: "amber", exceeded: "red" };
const date = (value: string) => new Date(`${value}T00:00:00Z`);
function shiftMonth(month: string, by: number) {
  const [year, number] = month.split("-").map(Number);
  return new Date(Date.UTC(year, number - 1 + by, 1)).toISOString().slice(0, 7);
}

export function AnalyticsScreen() {
  const t = useT(); const { language } = useContext(LanguageContext); const tr = language === "tr"; const locale = localeOf(language);
  const [period, setPeriod] = useState<string>("1"); const [month, setMonth] = useState(currentMonth); const [scope, setScope] = useState("personal"); const [accountId, setAccountId] = useState("all"); const [currency, setCurrency] = useState<Currency | "">("");
  const [data, setData] = useState<AnalyticsData | null>(null); const [loading, setLoading] = useState(true); const [error, setError] = useState<string | null>(null);
  const [show, setShow] = useState<FlowShow>("all");
  const [allCategories, setAllCategories] = useState(false);
  const dataVersion = useFinanceDataVersion();
  useEffect(() => {
    const controller = new AbortController();
    const params = new URLSearchParams({ period, month, scope, account: accountId });
    // Empty until one is chosen: the server starts with the user's currency.
    if (currency) params.set("currency", currency);
    void fetch(`/api/analytics?${params}`, { cache: "no-store", signal: controller.signal })
      .then(async (response) => {
        const payload = await response.json() as AnalyticsData & { error?: string };
        if (!response.ok) throw new Error(payload.error);
        setData(payload); setError(null);
        if (payload.filters.accountId !== accountId) setAccountId(payload.filters.accountId);
        if (currency && payload.filters.currency !== currency) setCurrency(payload.filters.currency);
      })
      .catch((reason) => { if (!(reason instanceof DOMException && reason.name === "AbortError")) setError(localized("Unable to load analytics.")); })
      .finally(() => { if (!controller.signal.aborted) setLoading(false); });
    return () => controller.abort();
  }, [accountId, currency, month, period, scope, tr, dataVersion]);

  const shown = data?.filters.currency ?? (currency || "TRY");
  const money = (value: number) => formatCurrency(value, shown, language);
  const compact = (value: number) => new Intl.NumberFormat(locale, { notation: "compact", maximumFractionDigits: 1 }).format(value);
  const percent = (value: number, digits = 0) => new Intl.NumberFormat(locale, { style: "percent", maximumFractionDigits: digits }).format(value);
  const changePercent = (value: number) => new Intl.NumberFormat(locale, { style: "percent", maximumFractionDigits: 0, signDisplay: "exceptZero" }).format(value);
  const dayText = (value: string, long = false) => new Intl.DateTimeFormat(locale, { day: "numeric", month: long ? "long" : "short", timeZone: "UTC" }).format(date(value));
  const monthText = (value: string, style: "long" | "short" = "long", year = true) => new Intl.DateTimeFormat(locale, { month: style, year: year ? (style === "long" ? "numeric" : "2-digit") : undefined, timeZone: "UTC" }).format(date(`${value.slice(0, 7)}-01`));

  const points = (() => {
    const series = data?.series;
    const format = (options: Intl.DateTimeFormatOptions, value: string) => new Intl.DateTimeFormat(locale, { ...options, timeZone: "UTC" }).format(date(value));
    return (series?.points ?? []).map((point) => {
      if (series?.granularity === "day") return { ...point, label: String(Number(point.start.slice(8))), title: format({ weekday: "long", day: "numeric", month: "long" }, point.start) };
      if (series?.granularity === "month") return { ...point, label: format({ month: "short", year: series.points.length === 12 ? "2-digit" : undefined }, point.start), title: format({ month: "long", year: "numeric" }, point.start) };
      const range = `${format({ day: "numeric", month: "short" }, point.start)} – ${format({ day: "numeric", month: "short" }, point.end)}`;
      return { ...point, label: format({ day: "numeric", month: "short" }, point.start), title: range };
    });
  })();

  const overview = data?.overview;
  const ended = data?.filters ?? { month, period: Number(period) };
  const rangeText = ended.period === 1 ? monthText(`${ended.month}-01`) : `${monthText(`${shiftMonth(ended.month, 1 - ended.period)}-01`)} – ${monthText(`${ended.month}-01`)}`;
  const granularity = data?.series.granularity ?? "day";
  const granularityText = granularity === "day" ? (t("day by day")) : granularity === "week" ? (t("by week")) : (t("by month"));
  const comparedWith = ended.period === 1 ? (t("vs last month")) : fill(t("vs previous {period} months"), { period: ended.period });
  const compareNote = overview?.running ? (t("up to the same day")) : "";

  /** Relative change, or null when there is too little before to compare with (over ten times says nothing). */
  const change = (now: number, before: number) => (before > 0 && now <= before * 10 ? (now - before) / before : null);
  const incomeChange = overview ? change(overview.toDate.income, overview.previous.income) : null;
  const expenseChange = overview ? change(overview.toDate.expense, overview.previous.expense) : null;
  const delta = (value: number | null, upIsGood: boolean) => value === null
    ? <small>{t("Cannot be compared with the previous period")}</small>
    : <small><em className={Math.round(value * 100) === 0 ? "" : (value > 0) === upIsGood ? "better" : "worse"}>{value > 0 ? <ArrowUpRight aria-hidden="true" /> : value < 0 ? <ArrowDownRight aria-hidden="true" /> : null}{changePercent(value)}</em> {comparedWith}{compareNote && `, ${compareNote}`}</small>;

  const names = { income: t("Income"), expense: t("Expenses"), net: t("Net") };
  const paceNames = { current: t("This period"), previous: t("Previous period") };
  const pace = (overview?.pace ?? []).map((entry, index) => ({ ...entry, label: granularity === "month" && points[index] ? points[index].label : granularity === "day" ? String(index + 1) : fill(t("Week {value}"), { value: index + 1 }) }));
  const lastPace = [...pace].reverse().find((entry) => entry.current !== null);
  const paceGap = lastPace && lastPace.previous !== null && lastPace.current !== null ? lastPace.current - lastPace.previous : null;

  // The same two charts, enlarged.
  const flowZoom: ZoomChart = {
    title: t("Income vs expense"), note: `${rangeText}, ${granularityText}`, compact,
    points: points.map((point) => ({ label: granularity === "day" ? dayText(point.start) : point.label, title: point.title })),
    series: [
      ...(show !== "expense" ? [{ name: names.income, color: "var(--chart-income)", values: points.map((point) => point.income) }] : []),
      ...(show !== "income" ? [{ name: names.expense, color: "var(--chart-expense)", values: points.map((point) => point.expense) }] : []),
    ],
    details: (index) => [
      { name: names.income, value: money(points[index].income), color: "var(--chart-income)" },
      { name: names.expense, value: money(points[index].expense), color: "var(--chart-expense)" },
      { name: names.net, value: money(points[index].income - points[index].expense) },
    ],
  };
  const paceZoom: ZoomChart = {
    title: t("Spending pace"), note: t("Expenses adding up over the period"), compact,
    points: pace.map((entry) => ({ label: entry.label, title: granularity === "day" ? fill(t("Day {value}"), { value: entry.label }) : entry.label })),
    series: [
      { name: paceNames.current, color: "var(--chart-current)", values: pace.map((entry) => entry.current) },
      { name: paceNames.previous, color: "var(--chart-previous)", values: pace.map((entry) => entry.previous), dashed: true },
    ],
    details: (index) => {
      const { current, previous } = pace[index];
      return [
        { name: paceNames.current, value: current === null ? "—" : money(current), color: "var(--chart-current)" },
        { name: paceNames.previous, value: previous === null ? "—" : money(previous), color: "var(--chart-previous)" },
        { name: t("Difference"), value: current === null || previous === null ? "—" : money(current - previous) },
      ];
    },
  };

  const categories = overview?.categories ?? [];
  const visible = allCategories ? categories : categories.slice(0, CATEGORY_LIMIT);
  const rest = allCategories ? [] : categories.slice(CATEGORY_LIMIT);
  const largestAmount = categories[0]?.amount ?? 1;
  const categoryRow = (entry: { name: string; amount: number; share: number; previous: number; count: number }) => {
    const value = change(entry.amount, entry.previous);
    return {
      name: entry.name, value: money(entry.amount), share: percent(entry.share), width: entry.amount / largestAmount,
      note: tr ? `${entry.count} işlem` : germanOr(entry.count === 1 ? "1 Transaktion" : `${entry.count} Transaktionen`, entry.count === 1 ? "1 transaction" : `${entry.count} transactions`),
      change: value === null || Math.round(value * 100) === 0 ? null : { text: changePercent(value), worse: value > 0 },
    };
  };
  const categoryRows = visible.map((entry) => categoryRow({ ...entry, name: categoryDisplayName(entry.name, language) === entry.name ? t(entry.name) : categoryDisplayName(entry.name, language) }));
  if (rest.length) categoryRows.push(categoryRow(rest.reduce((sum, entry) => ({ ...sum, amount: sum.amount + entry.amount, share: sum.share + entry.share, previous: sum.previous + entry.previous, count: sum.count + entry.count }), { name: fill(t("Other ({restCount})"), { restCount: rest.length }), amount: 0, share: 0, previous: 0, count: 0 })));

  const weekdays = overview?.weekdays ?? [];
  const topWeekday = Math.max(0, ...weekdays.map((entry) => entry.average));
  // 2024-01-01 is a Monday.
  const weekdayName = (index: number, style: "short" | "long") => new Intl.DateTimeFormat(locale, { weekday: style, timeZone: "UTC" }).format(new Date(Date.UTC(2024, 0, 1 + index)));
  const empty = overview && overview.transactions === 0;

  return <>
    <div className="page-head analytics-page-head"><div><h2>{t("Your financial patterns")}</h2><p>{rangeText}</p></div></div>
    <div className="analytics-bar panel">
      <div className="segmented" role="group" aria-label={t("Select period")}>{PERIODS.map((value) => <button type="button" key={value} aria-pressed={period === value} onClick={() => setPeriod(value)}>{tr ? `${value} ay` : germanOr(value === "1" ? "1 Monat" : `${value} Monate`, value === "1" ? "1 month" : `${value} months`)}</button>)}</div>
      <div className="month-nav"><button type="button" aria-label={t("Previous month")} onClick={() => setMonth(shiftMonth(month, -1))}><ChevronLeft /></button><b aria-live="polite">{monthText(`${month}-01`)}</b><button type="button" aria-label={t("Next month")} disabled={month >= currentMonth()} onClick={() => setMonth(shiftMonth(month, 1))}><ChevronRight /></button></div>
      <div className="analytics-selects">
        <Select value={scope} onValueChange={(value) => { setScope(value); setAccountId("all"); }}><SelectTrigger aria-label={t("Scope")}><SelectValue /></SelectTrigger><SelectContent><SelectItem value="personal">{t("Personal")}</SelectItem>{data?.filters.familyGroups.map((group) => <SelectItem value={`family:${group.id}`} key={group.id}>{group.name}</SelectItem>)}</SelectContent></Select>
        <Select value={accountId} onValueChange={(value) => { setAccountId(value); const selected = data?.filters.accounts.find((account) => account.id === value); if (selected) setCurrency(selected.currency); }}><SelectTrigger aria-label={t("Account")}><SelectValue /></SelectTrigger><SelectContent><SelectItem value="all">{t("All accounts")}</SelectItem>{data?.filters.accounts.map((account) => <SelectItem value={account.id} key={account.id}>{t(account.name)} · {account.currency}</SelectItem>)}</SelectContent></Select>
        <Select value={shown} disabled={accountId !== "all"} onValueChange={(value) => setCurrency(value as Currency)}><SelectTrigger aria-label={t("Currency")}><SelectValue /></SelectTrigger><SelectContent>{(data?.filters.currencies ?? ["TRY", "EUR", "USD", "GBP"]).map((item) => <SelectItem value={item} key={item}>{item}</SelectItem>)}</SelectContent></Select>
      </div>
    </div>
    {error && <p className="form-error" role="alert">{error}</p>}
    {!overview ? (loading ? <div className="panel" role="status" aria-live="polite">{t("Loading analytics…")}</div> : null) : <div className={`analytics-v2 ${loading ? "loading" : ""}`} aria-busy={loading}>
      <div className="analytics-kpis">
        <article className="panel"><span><ArrowDownLeft className="income" aria-hidden="true" />{t("Income")}</span><strong>{money(overview.income)}</strong>{delta(incomeChange, true)}</article>
        <article className="panel"><span><ArrowUpRight className="expense" aria-hidden="true" />{t("Expenses")}</span><strong>{money(overview.expense)}</strong>{delta(expenseChange, false)}</article>
        <article className="panel"><span><Wallet aria-hidden="true" />{t("Left over")}</span><strong>{money(overview.net)}</strong><small>{fill(t("{value} spent per day"), { value: money(overview.dailyExpense) })}</small></article>
        <article className="panel"><span><PiggyBank aria-hidden="true" />{t("Savings rate")}</span><strong>{overview.savingsRate === null ? "—" : percent(overview.savingsRate, 1)}</strong><small>{overview.savingsRate === null ? t("Add income to calculate your savings rate.") : (t("Share of income you did not spend"))}</small></article>
      </div>

      {empty ? <div className="panel empty-accounts"><Wallet /><h3>{t("No transactions in this period")}</h3><p>{t("Choose another month or period.")}</p></div> : <>
        <article className="panel analytics-wide">
          <div className="chart-head"><div><h3>{t("Income vs expense")}</h3><p>{rangeText}, {granularityText}</p></div><div className="segmented small" role="group" aria-label={t("Show in the chart")}>{([["all", t("All")], ["expense", names.expense], ["income", names.income]] as const).map(([value, label]) => <button type="button" key={value} aria-pressed={show === value} onClick={() => setShow(value)}>{label}</button>)}</div></div>
          <ZoomableChart chart={flowZoom} legend={<ChartLegend items={flowZoom.series} />}>
          <div className={`chart-scroll ${granularity}`} tabIndex={0} role="img" aria-label={fill(t("Income and expense chart, {rangeText}"), { rangeText })}><div className="chart-canvas tall"><FlowChart points={points} money={money} compact={compact} names={names} daily={granularity === "day"} show={show} /></div></div>
          </ZoomableChart>
          {overview.highest && <p className="chart-note">{tr ? <>En çok harcadığın gün <b>{dayText(overview.highest.date, true)}</b>: {money(overview.highest.amount)}</> : <>{germanOr("Höchste Ausgaben am", "Highest spending on")} <b>{dayText(overview.highest.date, true)}</b>: {money(overview.highest.amount)}</>}</p>}
          <details className="chart-table"><summary>{t("Show as a table")}</summary><div><table><thead><tr><th>{t("Date")}</th><th>{names.income}</th><th>{names.expense}</th><th>{names.net}</th></tr></thead><tbody>{points.filter((point) => point.income || point.expense).map((point) => <tr key={point.start}><td>{point.title}</td><td>{money(point.income)}</td><td>{money(point.expense)}</td><td>{money(point.income - point.expense)}</td></tr>)}</tbody></table></div></details>
        </article>

        <article className="panel">
          <div className="chart-head"><div><h3>{tr ? "Kategorilere göre gider" : localized("Spending by category")}</h3><p>{t("Change compared with the previous period")}</p></div></div>
          {categoryRows.length ? <CategoryBars rows={categoryRows} /> : <p className="empty-state">{t("No expenses in this period.")}</p>}
          {categories.length > CATEGORY_LIMIT && <button type="button" className="text-link" onClick={() => setAllCategories(!allCategories)}>{allCategories ? (t("Show less")) : (t("All categories"))}</button>}
        </article>

        <div className="analytics-stack">
        <article className="panel">
          <div className="chart-head"><div><h3>{t("Spending pace")}</h3><p>{t("Expenses adding up over the period")}</p></div></div>
          <ZoomableChart chart={paceZoom} legend={<ChartLegend items={paceZoom.series} />}>
          <div className="chart-canvas" role="img" aria-label={t("Cumulative expenses chart")}><PaceChart points={pace} money={money} compact={compact} names={paceNames} /></div>
          </ZoomableChart>
          {paceGap !== null && Math.round(paceGap) !== 0 && <p className="chart-note">{paceGap > 0
            ? (tr ? <>Önceki dönemin aynı noktasına göre <b>{money(paceGap)} fazla</b> harcadın.</> : <>{germanOr("Im Vergleich zum gleichen Zeitpunkt hast du", "Compared with the same point before, you spent")} <b>{germanOr(`${money(paceGap)} mehr ausgegeben`, `${money(paceGap)} more`)}</b>.</>)
            : (tr ? <>Önceki dönemin aynı noktasına göre <b>{money(-paceGap)} az</b> harcadın.</> : <>{germanOr("Im Vergleich zum gleichen Zeitpunkt hast du", "Compared with the same point before, you spent")} <b>{germanOr(`${money(-paceGap)} weniger ausgegeben`, `${money(-paceGap)} less`)}</b>.</>)}</p>}
        </article>
        <article className="panel">
          <div className="chart-head"><div><h3>{t("Days of the week")}</h3><p>{t("Average spending per day")}</p></div></div>
          <WeekdayBars days={weekdays.map((entry, index) => ({ label: weekdayName(index, "short"), title: weekdayName(index, "long"), value: compact(Math.round(entry.average)), height: topWeekday ? entry.average / topWeekday : 0, top: entry.average > 0 && entry.average === topWeekday }))} />
        </article>
        </div>

        <article className="panel">
          <div className="chart-head"><div><h3>{t("Largest expenses")}</h3><p>{rangeText}</p></div></div>
          {overview.topExpenses.length ? overview.topExpenses.slice(0, 6).map((item, index) => <div className="rank" key={item.id}><b>{index + 1}</b><span>{item.title}<small>{t(item.category)} · {dayText(item.date)}</small></span><strong>{money(item.amount)}</strong></div>) : <p className="empty-state">{t("No expenses in this period.")}</p>}
        </article>

        <article className="panel">
          <div className="chart-head"><div><h3>{t("Budget performance")}</h3><p>{monthText(`${ended.month}-01`)}</p></div></div>
          {scope === "personal" ? data?.budgets.length ? data.budgets.map((budget) => <div className="budget-row" key={budget.id}><div><b>{t(budget.categoryName)}</b><span>{money(budget.spent)} / {money(budget.limit)}</span></div><Progress value={Math.min(100, budget.usage)} /><small className={statusClass[budget.status]}>{budget.status === "exceeded" ? t("Limit exceeded") : (fill(t("{usage}% used"), { usage: budget.usage }))}</small></div>) : <p className="empty-state">{data?.filters.budgetCurrency !== data?.filters.currency ? (fill(t("Budgets are tracked in {budgetCurrency}."), { budgetCurrency: data?.filters.budgetCurrency })) : t("Create a budget to track it here.")}</p> : <p className="empty-state">{t("Shared family budgets are not configured.")}</p>}
        </article>
      </>}
    </div>}
  </>;
}
