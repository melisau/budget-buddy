"use client";

import { useCallback, useContext, useEffect, useState } from "react";
import { usePathname } from "next/navigation";
import { BellRing, Check, Clock3 } from "lucide-react";
import { toast } from "@/lib/toast";
import { BrandBadge } from "@/components/budgetbuddy/brand-badge";
import { LanguageContext } from "@/components/providers/language-provider";
import { AlertDialog, AlertDialogAction, AlertDialogCancel, AlertDialogContent, AlertDialogDescription, AlertDialogFooter, AlertDialogHeader, AlertDialogTitle } from "@/components/ui/alert-dialog";
import { Button } from "@/components/ui/button";
import { Dialog, DialogContent, DialogDescription, DialogHeader, DialogTitle } from "@/components/ui/dialog";
import { formatCurrency } from "@/lib/finance/currency";
import { notifyFinanceDataChanged } from "@/lib/finance/data-events";
import { brandFor, canSettleNow, daysUntil } from "@/lib/finance/recurring";
import type { Currency } from "@/types/finance";
import { localized, fill } from "@/lib/i18n/localized";

type Reminder = { id: string; title: string; amount: number; type: "income" | "expense"; nextDate: string; currency: string };

const SNOOZE_KEY = "budgetbuddy-reminder-snooze";
// Upcoming payments the user has already seen; kept until the payment date,
// when the reminder comes back with the "paid or not" question.
const SEEN_KEY = "budgetbuddy-reminder-seen";
const todayLocal = () => new Intl.DateTimeFormat("en-CA", { timeZone: "Europe/Istanbul" }).format(new Date());

/** "id:date" pairs the user postponed in this browser session. */
function readSnoozed(): string[] {
  try { return JSON.parse(window.sessionStorage.getItem(SNOOZE_KEY) ?? "[]") as string[]; } catch { return []; }
}
function snooze(reminder: Reminder) {
  try { window.sessionStorage.setItem(SNOOZE_KEY, JSON.stringify([...readSnoozed(), `${reminder.id}:${reminder.nextDate}`])); } catch { /* storage may be blocked */ }
}

/** "id:date" pairs of upcoming payments the user acknowledged in this browser. */
function readSeen(): string[] {
  try { return JSON.parse(window.localStorage.getItem(SEEN_KEY) ?? "[]") as string[]; } catch { return []; }
}
function markSeen(reminder: Reminder) {
  // Only the latest few are kept; older dates have passed anyway.
  try { window.localStorage.setItem(SEEN_KEY, JSON.stringify([...readSeen(), `${reminder.id}:${reminder.nextDate}`].slice(-50))); } catch { /* storage may be blocked */ }
}

/**
 * Before the payment date it only says that a payment is coming. From the
 * payment date on it asks: paid, skipped this time, or later. Paid and skipped
 * need a second, summarized confirmation so a stray tap cannot record or drop
 * a payment; closing the window only postpones it.
 */
export function RecurringReminder() {
  const pathname = usePathname();
  const { language } = useContext(LanguageContext);
  const [reminder, setReminder] = useState<Reminder | null>(null);
  const [confirming, setConfirming] = useState<"paid" | "skipped" | null>(null);
  const [busy, setBusy] = useState(false);

  const load = useCallback(async () => {
    try {
      const response = await fetch("/api/recurring/reminders", { cache: "no-store" });
      if (!response.ok) return;
      const { reminders } = await response.json() as { reminders: Reminder[] };
      const snoozed = readSnoozed();
      const seen = readSeen();
      const today = todayLocal();
      setReminder(reminders.find((item) => {
        const key = `${item.id}:${item.nextDate}`;
        return !snoozed.includes(key) && (canSettleNow(item.nextDate, today) || !seen.includes(key));
      }) ?? null);
    } catch { /* a reminder is never worth an error message */ }
  }, []);

  useEffect(() => { const timer = window.setTimeout(() => void load(), 0); return () => window.clearTimeout(timer); }, [load, pathname]);

  if (!reminder) return null;
  const money = formatCurrency(reminder.amount, (reminder.currency || "TRY") as Currency, language);
  const date = new Intl.DateTimeFormat(localized("en-US"), { day: "numeric", month: "long", timeZone: "UTC" }).format(new Date(`${reminder.nextDate}T00:00:00Z`));
  const days = daysUntil(reminder.nextDate, todayLocal());
  const when = days < 0 ? (fill(localized("{value} days overdue"), { value: -days })) : days === 0 ? (localized("today")) : days === 1 ? (localized("tomorrow")) : fill(localized("in {days} days"), { days });
  const income = reminder.type === "income";
  const due = canSettleNow(reminder.nextDate, todayLocal());

  const later = () => { snooze(reminder); setReminder(null); void load(); };
  const gotIt = () => { markSeen(reminder); setReminder(null); void load(); };
  const settle = async (paid: boolean) => {
    setBusy(true);
    try {
      const response = await fetch(`/api/recurring/${reminder.id}/settle`, { method: "POST", headers: { "Content-Type": "application/json" }, body: JSON.stringify({ date: reminder.nextDate, paid }) });
      if (!response.ok && response.status !== 409) throw new Error();
      toast.success(paid ? (fill(localized("{title} recorded."), { title: reminder.title })) : (fill(localized("{title} skipped this time."), { title: reminder.title })));
      if (paid) notifyFinanceDataChanged();
      setConfirming(null);
      await load();
    } catch {
      toast.error(localized("Unable to update the payment. Try again."));
    } finally { setBusy(false); }
  };

  return <>
    <Dialog open={confirming === null} onOpenChange={(open) => { if (!open) { if (due) later(); else gotIt(); } }}>
      <DialogContent className={`reminder-pop ${income ? "income" : "expense"}`}>
        <DialogHeader className="reminder-head">
          <span className="reminder-icon">{brandFor(reminder.title) ? <BrandBadge name={reminder.title} size={34} /> : <BellRing aria-hidden="true" />}</span>
          <div>
            <small>{income ? (localized("Income reminder")) : (localized("Payment reminder"))}</small>
            <DialogTitle>{reminder.title}</DialogTitle>
          </div>
        </DialogHeader>
        <dl className="reminder-facts">
          <div><dt>{localized("Amount")}</dt><dd className="sum">{income ? "+" : "−"}{money}</dd></div>
          <div><dt>{localized("Date")}</dt><dd>{date}<span className={`reminder-when ${days < 0 ? "late" : ""}`}>{when}</span></dd></div>
        </dl>
        {due ? <>
          <DialogDescription>{income ? (localized("Did this income arrive?")) : (localized("Did you make this payment?"))}</DialogDescription>
          <div className="reminder-actions">
            <Button size="lg" onClick={() => setConfirming("paid")}><Check />{income ? (localized("Received")) : (localized("Paid"))}</Button>
            <Button variant="outline" onClick={() => setConfirming("skipped")}>{income ? (localized("Not received this time")) : (localized("Not paid this time"))}</Button>
            <Button variant="outline" onClick={later}><Clock3 />{localized("Remind me later")}</Button>
          </div>
        </> : <>
          <DialogDescription>{income ? (localized("This income is coming up. On its date you can mark whether it arrived.")) : (localized("This payment is coming up. On its date you can mark whether it was paid."))}</DialogDescription>
          <div className="reminder-actions">
            <Button size="lg" onClick={gotIt}><Check />{localized("Got it")}</Button>
          </div>
        </>}
      </DialogContent>
    </Dialog>
    <AlertDialog open={confirming !== null} onOpenChange={(open) => { if (!open && !busy) setConfirming(null); }}>
      <AlertDialogContent>
        <AlertDialogHeader>
          <AlertDialogTitle>{confirming === "paid" ? (income ? (localized("Record this income?")) : localized("Record as paid?")) : (localized("Skip this time?"))}</AlertDialogTitle>
          <AlertDialogDescription>
            {confirming === "paid"
              ? (fill(localized("“{title}” · {money} · {date}. It will be added to your transactions."), { title: reminder.title, money, date }))
              : (fill(localized("“{title}” · {money} · {date}. No transaction is added for this time; the next payment is reminded as usual."), { title: reminder.title, money, date }))}
          </AlertDialogDescription>
        </AlertDialogHeader>
        <AlertDialogFooter>
          <AlertDialogCancel disabled={busy}>{localized("Go back")}</AlertDialogCancel>
          <AlertDialogAction disabled={busy} onClick={(event) => { event.preventDefault(); void settle(confirming === "paid"); }}>{busy ? "…" : confirming === "paid" ? (localized("Yes, record it")) : (localized("Yes, skip"))}</AlertDialogAction>
        </AlertDialogFooter>
      </AlertDialogContent>
    </AlertDialog>
  </>;
}
