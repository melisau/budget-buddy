// Pure date rules for recurring items (rent, salary, bills, subscriptions).
// No imports, so it can be unit-tested directly.

export type Frequency = "weekly" | "monthly" | "yearly";
export const frequencies: readonly Frequency[] = ["weekly", "monthly", "yearly"];

/** An item repeats every `interval` weeks, months or years. */
export const MAX_INTERVAL = 60;

/** How many missed occurrences one run may create; older ones are skipped. */
export const MAX_CATCH_UP = 36;
const MAX_STEPS = 20_000;

function split(date: string): [number, number, number] {
  const [year, month, day] = date.split("-").map(Number);
  return [year, month, day];
}

function format(year: number, month: number, day: number): string {
  return `${String(year).padStart(4, "0")}-${String(month).padStart(2, "0")}-${String(day).padStart(2, "0")}`;
}

function daysInMonth(year: number, month: number): number {
  return new Date(Date.UTC(year, month, 0)).getUTCDate();
}

/**
 * The n-th occurrence (0 is the start date). Always counted from the start
 * date, so a rent due on the 31st stays on the 31st in months that have it
 * instead of drifting to the 28th after February.
 */
export function occurrenceAt(start: string, frequency: Frequency, index: number, interval = 1): string {
  const n = index * interval;
  const [year, month, day] = split(start);
  if (frequency === "weekly") {
    return new Date(Date.UTC(year, month - 1, day + 7 * n)).toISOString().slice(0, 10);
  }
  if (frequency === "monthly") {
    const total = month - 1 + n;
    const targetYear = year + Math.floor(total / 12);
    const targetMonth = (total % 12) + 1;
    return format(targetYear, targetMonth, Math.min(day, daysInMonth(targetYear, targetMonth)));
  }
  const targetYear = year + n;
  return format(targetYear, month, Math.min(day, daysInMonth(targetYear, month)));
}

/** Occurrences with `from <= date <= to`, oldest first. */
export function occurrencesBetween(start: string, frequency: Frequency, from: string, to: string, interval = 1): string[] {
  const dates: string[] = [];
  for (let n = 0; n < MAX_STEPS; n += 1) {
    const date = occurrenceAt(start, frequency, n, interval);
    if (date > to) break;
    if (date >= from) dates.push(date);
  }
  return dates;
}

/** The first occurrence strictly after `after`. */
export function nextOccurrenceAfter(start: string, frequency: Frequency, after: string, interval = 1): string {
  for (let n = 0; n < MAX_STEPS; n += 1) {
    const date = occurrenceAt(start, frequency, n, interval);
    if (date > after) return date;
  }
  return occurrenceAt(start, frequency, MAX_STEPS, interval);
}

export type RecurringSchedule = { startDate: string; frequency: Frequency; interval?: number; nextDate: string; endDate: string | null };

/**
 * What to create today: every occurrence from `nextDate` up to today (and up
 * to the end date), the new `nextDate`, and whether the schedule is over.
 */
export function dueOccurrences(schedule: RecurringSchedule, today: string): { dates: string[]; nextDate: string; finished: boolean } {
  const upTo = schedule.endDate && schedule.endDate < today ? schedule.endDate : today;
  const all = occurrencesBetween(schedule.startDate, schedule.frequency, schedule.nextDate, upTo, schedule.interval);
  const dates = all.slice(-MAX_CATCH_UP);
  const nextDate = nextOccurrenceAfter(schedule.startDate, schedule.frequency, upTo, schedule.interval);
  return { dates, nextDate, finished: schedule.endDate !== null && nextDate > schedule.endDate };
}

/**
 * Payments of a schedule that falls before `today`, oldest first, for a new
 * item the user says was already paid since its start date. At most
 * MAX_CATCH_UP of the latest ones, and none after the end date.
 */
export function pastOccurrences(schedule: Omit<RecurringSchedule, "nextDate">, today: string): string[] {
  if (schedule.startDate >= today) return [];
  const last = new Date(`${today}T00:00:00Z`);
  last.setUTCDate(last.getUTCDate() - 1);
  const yesterday = last.toISOString().slice(0, 10);
  const upTo = schedule.endDate && schedule.endDate < yesterday ? schedule.endDate : yesterday;
  return occurrencesBetween(schedule.startDate, schedule.frequency, schedule.startDate, upTo, schedule.interval).slice(-MAX_CATCH_UP);
}

/** Cost per month, so weekly, monthly and yearly subscriptions can be added up. */
export function monthlyEquivalent(amount: number, frequency: Frequency, interval = 1): number {
  const perMonth = frequency === "weekly" ? (amount * 52) / 12 : frequency === "yearly" ? amount / 12 : amount;
  return Math.round((perMonth / interval) * 100) / 100;
}

/** Whole days from `today` to `date` (negative when it is in the past). */
export function daysUntil(date: string, today: string): number {
  const [ay, am, ad] = split(today);
  const [by, bm, bd] = split(date);
  return Math.round((Date.UTC(by, bm - 1, bd) - Date.UTC(ay, am - 1, ad)) / 86_400_000);
}

/** Popular subscriptions offered as one-tap presets. */
export const subscriptionPresets = ["Spotify", "Netflix", "YouTube Premium", "Disney+", "Amazon Prime", "Apple iCloud", "Claude", "ChatGPT", "Google One", "Exxen"] as const;

/** Reminder choices: days before the payment date. `null` means no reminder (created automatically). */
export const reminderOptions = [0, 1, 3, 7] as const;
export type ReminderDays = (typeof reminderOptions)[number];

export function parseReminderDays(value: unknown): ReminderDays | null {
  const days = typeof value === "string" && value !== "" ? Number(value) : value;
  return reminderOptions.find((option) => option === days) ?? null;
}

/** True once the reminder window for `nextDate` has opened (and stays true until the payment is settled). */
export function reminderIsDue(nextDate: string, reminderDays: number | null, today: string): boolean {
  return reminderDays !== null && daysUntil(nextDate, today) <= reminderDays;
}

/**
 * Whether to ask "paid or not this time?" yet. Before the payment date a
 * reminder only says that it is coming, because nothing has been charged.
 */
export function canSettleNow(nextDate: string, today: string): boolean {
  return daysUntil(nextDate, today) <= 0;
}

/** After the payment on `date` is settled: the following date, and whether the schedule is over. */
export function afterSettling(schedule: Omit<RecurringSchedule, "nextDate">, date: string): { nextDate: string; finished: boolean } {
  const nextDate = nextOccurrenceAfter(schedule.startDate, schedule.frequency, date, schedule.interval);
  return { nextDate, finished: schedule.endDate !== null && nextDate > schedule.endDate };
}

type Schedule = { startDate: string; frequency: Frequency; interval: number };

/**
 * The next date after an edit. While the schedule itself is unchanged it stays,
 * so a payment that was already paid or skipped does not become due again.
 */
export function nextDateAfterEdit(before: Schedule & { nextDate: string }, after: Schedule, fresh: string): string {
  const same = before.startDate === after.startDate && before.frequency === after.frequency && before.interval === after.interval;
  return same ? before.nextDate : fresh;
}

/** Brand color and short mark for the popular subscription presets. */
export const presetBrands: Record<(typeof subscriptionPresets)[number], { color: string; mark: string }> = {
  Spotify: { color: "#1ED760", mark: "S" },
  Netflix: { color: "#E50914", mark: "N" },
  "YouTube Premium": { color: "#FF0000", mark: "▶" },
  "Disney+": { color: "#113CCF", mark: "D+" },
  "Amazon Prime": { color: "#FF9900", mark: "a" },
  "Apple iCloud": { color: "#3693F3", mark: "☁" },
  Claude: { color: "#D97757", mark: "C" },
  ChatGPT: { color: "#10A37F", mark: "G" },
  "Google One": { color: "#4285F4", mark: "1" },
  Exxen: { color: "#F5B700", mark: "E" },
};

/** The brand for a recurring item's title, when it matches a preset (case-insensitive). */
export function brandFor(title: string) {
  const key = subscriptionPresets.find((preset) => preset.toLowerCase() === title.trim().toLowerCase());
  return key ? { name: key, ...presetBrands[key] } : null;
}

type Groupable = { kind: "regular" | "subscription"; type: "income" | "expense"; categoryName: string };

/** Subscriptions are items added as one, and any expense filed under the default Subscriptions category. */
export function isSubscriptionItem(item: Groupable): boolean {
  return item.kind === "subscription" || (item.type === "expense" && item.categoryName === "Subscriptions");
}

/** Monthly totals of the active items, and the active expense that comes up first. Paused items are left out. */
export function summarizeRecurring<T extends { type: "income" | "expense"; active: boolean; monthlyAmount: number; nextDate: string }>(items: readonly T[]) {
  const active = items.filter((item) => item.active);
  const expenses = active.filter((item) => item.type === "expense");
  const incomes = active.filter((item) => item.type === "income");
  const total = (list: T[]) => Math.round(list.reduce((sum, item) => sum + item.monthlyAmount, 0) * 100) / 100;
  const next = expenses.reduce<T | null>((first, item) => (!first || item.nextDate < first.nextDate ? item : first), null);
  return { expense: total(expenses), income: total(incomes), expenseCount: expenses.length, incomeCount: incomes.length, next };
}
