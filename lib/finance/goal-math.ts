// Pure rules for savings goals. No imports, so it can be unit-tested directly.

export type GoalAmounts = { target_amount: number; current_amount: number; deadline: string | null };

const AVERAGE_MONTH_DAYS = 365.25 / 12;

/** Whole days from `today` to the deadline (negative when it has passed), or null without one. */
export function daysLeft(deadline: string | null, today: string): number | null {
  if (!deadline) return null;
  return Math.round((Date.parse(`${deadline.slice(0, 10)}T00:00:00Z`) - Date.parse(`${today}T00:00:00Z`)) / 86_400_000);
}

export function goalRemaining(goal: GoalAmounts): number {
  return Math.max(0, Number(goal.target_amount) - Number(goal.current_amount));
}

/** What to put aside each month to make the deadline (months rounded up), or null when there is no deadline ahead or nothing left. */
export function monthlyNeeded(goal: GoalAmounts, today: string): number | null {
  const days = daysLeft(goal.deadline, today);
  const remaining = goalRemaining(goal);
  if (days === null || days < 0 || remaining === 0) return null;
  return remaining / Math.max(1, Math.ceil(days / AVERAGE_MONTH_DAYS));
}

/** Nearest deadline first, then goals without one, then completed goals. */
export function sortGoals<T extends GoalAmounts>(goals: readonly T[]): T[] {
  const rank = (goal: T) => (goalRemaining(goal) === 0 ? 2 : goal.deadline ? 0 : 1);
  return [...goals].sort((a, b) => rank(a) - rank(b) || (a.deadline ?? "").localeCompare(b.deadline ?? ""));
}

export function summarizeGoals(goals: readonly GoalAmounts[], today: string) {
  return {
    saved: goals.reduce((sum, goal) => sum + Number(goal.current_amount), 0),
    remaining: goals.reduce((sum, goal) => sum + goalRemaining(goal), 0),
    monthly: goals.reduce((sum, goal) => sum + (monthlyNeeded(goal, today) ?? 0), 0),
  };
}
