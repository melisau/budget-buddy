"use client";

import { useCallback, useContext, useEffect, useState } from "react";
import { Ellipsis, Pencil, Trash2, Wallet } from "lucide-react";
import { toast } from "@/lib/toast";
import { LanguageContext } from "@/components/providers/language-provider";
import { AmountInput } from "@/components/ui/amount-input";
import { Button } from "@/components/ui/button";
import { useConfirm } from "@/components/ui/use-confirm";
import { Dialog, DialogContent, DialogDescription, DialogHeader, DialogTitle } from "@/components/ui/dialog";
import { DropdownMenu, DropdownMenuContent, DropdownMenuItem, DropdownMenuSeparator, DropdownMenuTrigger } from "@/components/ui/dropdown-menu";
import { BudgetBar } from "@/components/budgetbuddy/budget-bar";
import { budgetPace } from "@/lib/finance/budget-pace";
import { RequiredMark } from "@/components/ui/required-mark";
import { formatCurrency } from "@/lib/finance/currency";
import { useFinanceDataVersion } from "@/lib/finance/data-events";
import type { Currency } from "@/types/finance";
import { localized, fill } from "@/lib/i18n/localized";

type Total = { available: boolean; limit: number | null; spent: number; income: number; usage: number; status: "safe" | "approaching" | "critical" | "exceeded"; currency: Currency };

/**
 * One overall spending limit for the whole month, above the per-category
 * budgets, with this month's total spending and income for context.
 */
export function TotalBudgetCard({ month }: { month: string }) {
  const [confirm, confirmDialog] = useConfirm();
  const { language } = useContext(LanguageContext);
  const tr = language === "tr";
  const version = useFinanceDataVersion();
  const [data, setData] = useState<Total | null>(null);
  const [failed, setFailed] = useState(false);
  const [editing, setEditing] = useState(false);
  const [amount, setAmount] = useState("");
  const [busy, setBusy] = useState(false);

  const load = useCallback(async () => {
    try {
      const response = await fetch(`/api/budgets/total?month=${month}`, { cache: "no-store" });
      if (!response.ok) throw new Error();
      setData(await response.json() as Total);
      setFailed(false);
    } catch { setFailed(true); }
  }, [month]);

  useEffect(() => { const timer = window.setTimeout(() => void load(), 0); return () => window.clearTimeout(timer); }, [load, version]);

  if (failed) return <div className="panel total-budget"><p className="m-0 text-sm">{localized("Unable to load the overall budget.")}</p></div>;
  if (!data) return <div className="panel total-budget" role="status"><p className="m-0 text-sm">{localized("Loading the overall budget…")}</p></div>;
  if (!data.available) return null;

  const money = (value: number) => formatCurrency(value, data.currency, language);
  const open = (value?: number) => { setAmount(value ? String(value) : data.limit ? String(data.limit) : ""); setEditing(true); };
  const save = async (event: React.FormEvent) => {
    event.preventDefault();
    setBusy(true);
    try {
      const response = await fetch("/api/budgets/total", { method: "PUT", headers: { "Content-Type": "application/json" }, body: JSON.stringify({ month, amountLimit: amount }) });
      if (!response.ok) throw new Error();
      setData(await response.json() as Total);
      setEditing(false);
      toast.success(localized("Overall budget saved."));
    } catch { toast.error(localized("Unable to save the overall budget.")); }
    finally { setBusy(false); }
  };
  const remove = async () => {
    if (!await confirm(localized("Remove this month's overall budget? Category budgets stay."), localized("Remove"))) return;
    setBusy(true);
    try {
      const response = await fetch("/api/budgets/total", { method: "DELETE", headers: { "Content-Type": "application/json" }, body: JSON.stringify({ month }) });
      if (!response.ok) throw new Error();
      await load();
    } catch { toast.error(localized("Unable to remove.")); }
    finally { setBusy(false); }
  };

  const today = new Intl.DateTimeFormat("en-CA", { timeZone: "Europe/Istanbul" }).format(new Date());
  const pace = budgetPace(data.limit ?? 0, data.spent, month, today);
  const running = month === today.slice(0, 7);
  const left = (data.limit ?? 0) - data.spent;

  return <article className="panel total-budget">{confirmDialog}
    <div className="total-budget-head">
      <span className="total-budget-icon" aria-hidden="true"><Wallet /></span>
      <div className="min-w-0 flex-1">
        <h3>{localized("Overall monthly budget")}</h3>
        <p>{data.limit === null ? (localized("Set one limit for all spending this month.")) : (localized("Spending across all categories"))}</p>
      </div>
      {data.limit !== null && <DropdownMenu>
        <DropdownMenuTrigger asChild><Button variant="ghost" size="icon" disabled={busy} aria-label={localized("Overall budget options")}><Ellipsis /></Button></DropdownMenuTrigger>
        <DropdownMenuContent align="end"><DropdownMenuItem onSelect={() => open()}><Pencil />{localized("Edit")}</DropdownMenuItem><DropdownMenuSeparator /><DropdownMenuItem variant="destructive" onSelect={() => void remove()}><Trash2 />{localized("Remove")}</DropdownMenuItem></DropdownMenuContent>
      </DropdownMenu>}
    </div>

    {data.limit === null
      ? <div className="total-budget-empty">
        <dl><div><dt>{localized("Income this month")}</dt><dd>{money(data.income)}</dd></div><div><dt>{localized("Spending this month")}</dt><dd>{money(data.spent)}</dd></div></dl>
        <div className="flex flex-wrap gap-2"><Button onClick={() => open()}>{localized("Set an overall budget")}</Button>{data.income > 0 && <Button variant="outline" onClick={() => open(Math.round(data.income))}>{fill(localized("Same as income ({value})"), { value: money(data.income) })}</Button>}</div>
      </div>
      : <>
        <div className="total-budget-left"><strong className={left < 0 ? "over" : ""}>{money(Math.abs(left))}</strong><span>{left < 0 ? (localized("over the limit")) : (localized("left"))}</span></div>
        <BudgetBar usage={data.usage} status={data.status} elapsed={running ? pace.elapsed : null} label={fill(localized("{usage}% of the overall budget used"), { usage: data.usage })} />
        <dl>
          <div><dt>{localized("Spent")}</dt><dd>{money(data.spent)} / {money(data.limit)}</dd></div>
          {running && pace.perDay !== null && <div><dt>{fill(localized("For the next {daysLeft} days"), { daysLeft: pace.daysLeft })}</dt><dd>{fill(localized("{value} a day"), { value: money(pace.perDay) })}</dd></div>}
          <div><dt>{localized("Income this month")}</dt><dd>{money(data.income)}</dd></div>
        </dl>
        {data.income > 0 && data.limit > data.income && <p className="total-budget-income">{localized("Your budget is higher than your income.")}</p>}
      </>}

    <Dialog open={editing} onOpenChange={setEditing}>
      <DialogContent>
        <DialogHeader><DialogTitle>{localized("Overall monthly budget")}</DialogTitle><DialogDescription>{localized("How much do you want to spend at most this month, across all categories?")}</DialogDescription></DialogHeader>
        <form className="grid gap-4" onSubmit={(event) => void save(event)}>
          <label className="grid gap-1 text-sm font-semibold"><span className="field-label">{tr ? "Aylık üst sınır" : localized("Monthly limit")}<RequiredMark /></span><AmountInput required value={amount} onValue={setAmount} autoFocus /></label>
          {data.income > 0 && <Button type="button" variant="outline" onClick={() => setAmount(String(Math.round(data.income)))}>{fill(localized("Same as income: {value}"), { value: money(data.income) })}</Button>}
          <Button type="submit" disabled={busy || !(Number(amount) > 0)}>{busy ? "…" : localized("Save")}</Button>
        </form>
      </DialogContent>
    </Dialog>
  </article>;
}
