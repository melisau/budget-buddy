// Chart buckets for the analytics page:
//   1 month  → every day of the month (28–31)
//   3 months → Monday-based weeks (about 13)
//   6, 12 months → months

/** `count` is how many income and expense entries fall in the bucket. */
export type SeriesPoint = { start: string; end: string; income: number; expense: number; count: number };
export type Series = { granularity: "day" | "week" | "month"; points: SeriesPoint[] };
export type SeriesItem = { type: "income" | "expense"; amount: number | string; transaction_date: string };

const iso = (date: Date) => date.toISOString().slice(0, 10);
const utc = (value: string) => new Date(`${value}T00:00:00Z`);

function addDays(value: string, days: number) {
  const date = utc(value);
  date.setUTCDate(date.getUTCDate() + days);
  return iso(date);
}

function monthStart(endMonth: string, offset: number) {
  const [year, month] = endMonth.split("-").map(Number);
  return iso(new Date(Date.UTC(year, month - 1 + offset, 1)));
}

function monthEnd(endMonth: string, offset: number) {
  const [year, month] = endMonth.split("-").map(Number);
  return iso(new Date(Date.UTC(year, month + offset, 0)));
}

/** First and last day of the `period` months that end with `endMonth`. */
export function periodBounds(endMonth: string, period: number): [string, string] {
  return [monthStart(endMonth, 1 - period), monthEnd(endMonth, 0)];
}

function ranges(endMonth: string, period: number): { granularity: Series["granularity"]; spans: [string, string][] } {
  const last = monthEnd(endMonth, 0);
  if (period === 1) {
    const first = monthStart(endMonth, 0);
    const spans: [string, string][] = [];
    for (let day = first; day <= last; day = addDays(day, 1)) spans.push([day, day]);
    return { granularity: "day", spans };
  }
  if (period === 3) {
    const first = monthStart(endMonth, -2);
    const spans: [string, string][] = [];
    const weekday = (utc(first).getUTCDay() + 6) % 7; // Monday = 0
    for (let start = addDays(first, -weekday); start <= last; start = addDays(start, 7)) {
      const end = addDays(start, 6);
      spans.push([start < first ? first : start, end > last ? last : end]);
    }
    return { granularity: "week", spans };
  }
  return {
    granularity: "month",
    spans: Array.from({ length: period }, (_, index) => [monthStart(endMonth, index - period + 1), monthEnd(endMonth, index - period + 1)] as [string, string]),
  };
}

export function analyticsSeries(items: readonly SeriesItem[], endMonth: string, period: number): Series {
  const { granularity, spans } = ranges(endMonth, period);
  const points = spans.map(([start, end]) => {
    const inside = items.filter((item) => item.transaction_date >= start && item.transaction_date <= end);
    const total = (type: SeriesItem["type"]) => inside.filter((item) => item.type === type).reduce((sum, item) => sum + Number(item.amount), 0);
    return { start, end, income: total("income"), expense: total("expense"), count: inside.length };
  });
  return { granularity, points };
}
