// Figures around the analytics chart: totals compared with the previous period,
// spending by category and weekday, and how spending adds up over the period.
import { analyticsSeries, periodBounds, type SeriesItem } from "./analytics-series.ts";

export type OverviewItem = SeriesItem & { id: string; title: string; category: string };
export type CategoryTotal = { name: string; amount: number; share: number; previous: number; count: number };
export type AnalyticsOverview = {
  income: number; expense: number; net: number; savingsRate: number | null;
  /** The same totals up to today, and for the same stretch of the previous period. */
  toDate: { income: number; expense: number };
  previous: { income: number; expense: number };
  /** True while the period is still running; comparisons then stop at today. */
  running: boolean;
  days: number; dailyExpense: number; transactions: number;
  highest: { date: string; amount: number } | null;
  categories: CategoryTotal[];
  /** Monday first. */
  weekdays: { total: number; average: number }[];
  /** Cumulative expenses per chart bucket; null where the period has not got to yet. */
  pace: { current: number | null; previous: number | null }[];
  topExpenses: { id: string; title: string; category: string; amount: number; date: string }[];
};

const DAY = 86_400_000;
const time = (date: string) => Date.parse(`${date}T00:00:00Z`);
const daysBetween = (from: string, to: string) => Math.round((time(to) - time(from)) / DAY) + 1;
const round = (value: number) => Math.round(value * 100) / 100;

function shiftMonth(month: string, by: number) {
  const [year, number] = month.split("-").map(Number);
  return new Date(Date.UTC(year, number - 1 + by, 1)).toISOString().slice(0, 7);
}

function total(items: readonly SeriesItem[], type: "income" | "expense") {
  return round(items.reduce((sum, item) => (item.type === type ? sum + Number(item.amount) : sum), 0));
}

function runningTotal(values: number[]) {
  let sum = 0;
  return values.map((value) => round(sum += value));
}

export function analyticsOverview(items: readonly OverviewItem[], endMonth: string, period: number, today: string): AnalyticsOverview {
  const [first, last] = periodBounds(endMonth, period);
  const previousMonth = shiftMonth(endMonth, -period);
  const [previousFirst, previousLast] = periodBounds(previousMonth, period);
  const running = today >= first && today < last;
  const until = running ? today : last;
  // The same day of the same month one period earlier, or that month's last day.
  const sameMonth = shiftMonth(until.slice(0, 7), -period);
  const sameMonthEnd = periodBounds(sameMonth, 1)[1];
  const sameDay = `${sameMonth}-${until.slice(8)}`;
  const previousUntil = running ? (sameDay < sameMonthEnd ? sameDay : sameMonthEnd) : previousLast;

  const within = (from: string, to: string) => items.filter((item) => item.transaction_date >= from && item.transaction_date <= to);
  const current = within(first, last), toDate = within(first, until);
  const previous = within(previousFirst, previousUntil);
  const expenses = current.filter((item) => item.type === "expense");
  const expensesToDate = toDate.filter((item) => item.type === "expense");
  const income = total(current, "income"), expense = total(current, "expense");

  const byCategory = new Map<string, CategoryTotal>();
  const category = (name: string) => {
    if (!byCategory.has(name)) byCategory.set(name, { name, amount: 0, share: 0, previous: 0, count: 0 });
    return byCategory.get(name)!;
  };
  for (const item of expenses) { const entry = category(item.category); entry.amount += Number(item.amount); entry.count += 1; }
  for (const item of previous) if (item.type === "expense") category(item.category).previous += Number(item.amount);

  const byDay = new Map<string, number>();
  for (const item of expenses) byDay.set(item.transaction_date, (byDay.get(item.transaction_date) ?? 0) + Number(item.amount));
  const highest = [...byDay].reduce<{ date: string; amount: number } | null>((best, [date, amount]) => (!best || amount > best.amount ? { date, amount: round(amount) } : best), null);

  const weekdays = Array.from({ length: 7 }, () => ({ total: 0, average: 0 }));
  const weekday = (date: string) => (new Date(time(date)).getUTCDay() + 6) % 7;
  for (const item of expensesToDate) weekdays[weekday(item.transaction_date)].total += Number(item.amount);
  const occurrences = Array<number>(7).fill(0);
  for (let at = time(first); today >= first && at <= time(until); at += DAY) occurrences[(new Date(at).getUTCDay() + 6) % 7] += 1;
  weekdays.forEach((entry, index) => { entry.total = round(entry.total); entry.average = occurrences[index] ? round(entry.total / occurrences[index]) : 0; });

  const points = analyticsSeries(items, endMonth, period).points;
  const previousPoints = analyticsSeries(items, previousMonth, period).points;
  const currentSums = runningTotal(points.map((point) => point.expense));
  const previousSums = runningTotal(previousPoints.map((point) => point.expense));
  const pace = Array.from({ length: Math.max(points.length, previousPoints.length) }, (_, index) => ({
    current: points[index] && points[index].start <= until && today >= first ? currentSums[index] : null,
    previous: previousSums[index] ?? null,
  }));

  const days = today < first ? 0 : daysBetween(first, until);
  return {
    income, expense, net: round(income - expense),
    savingsRate: income > 0 ? (income - expense) / income : null,
    toDate: { income: total(toDate, "income"), expense: total(toDate, "expense") },
    previous: { income: total(previous, "income"), expense: total(previous, "expense") },
    running, days, transactions: current.length,
    dailyExpense: days ? round(total(toDate, "expense") / days) : 0,
    highest,
    categories: [...byCategory.values()].filter((entry) => entry.amount > 0)
      .map((entry) => ({ ...entry, amount: round(entry.amount), previous: round(entry.previous), share: expense > 0 ? entry.amount / expense : 0 }))
      .sort((a, b) => b.amount - a.amount),
    weekdays, pace,
    topExpenses: [...expenses].sort((a, b) => Number(b.amount) - Number(a.amount)).slice(0, 8)
      .map((item) => ({ id: item.id, title: item.title, category: item.category, amount: Number(item.amount), date: item.transaction_date })),
  };
}
