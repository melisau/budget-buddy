/** A budget's progress, with a thin mark for how much of the month has passed. */
export function BudgetBar({ usage, status, elapsed, label }: { usage: number; status: "safe" | "approaching" | "critical" | "exceeded"; elapsed: number | null; label: string }) {
  return <span className={`budget-bar ${status}`} role="progressbar" aria-label={label} aria-valuemin={0} aria-valuemax={100} aria-valuenow={Math.min(100, usage)}>
    <i style={{ width: `${Math.min(100, usage)}%` }} />
    {elapsed !== null && <em style={{ left: `${elapsed * 100}%` }} aria-hidden="true" />}
  </span>;
}
