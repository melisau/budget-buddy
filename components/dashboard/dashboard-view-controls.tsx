"use client";

import { useContext, useEffect, useState } from "react";
import { CalendarDays, Check, ChevronLeft, ChevronRight, Coins, Landmark, Layers, SlidersHorizontal, UserRound, Users } from "lucide-react";
import { LanguageContext, useT } from "@/components/providers/language-provider";
import { Button } from "@/components/ui/button";
import { Dialog, DialogContent, DialogDescription, DialogHeader, DialogTitle, DialogTrigger } from "@/components/ui/dialog";
import type { Currency } from "@/types/finance";
import { localized } from "@/lib/i18n/localized";

export type DashboardView = { month: string; scope: string; accountId: string; currency: Currency };
type Account = { id: string; name: string; currency: Currency };
const symbols: Record<Currency, string> = { TRY: "₺", EUR: "€", USD: "$", GBP: "£" };
type Filters = { accounts: Account[]; familyGroups: { id: string; name: string }[]; currencies: Currency[]; defaultCurrency?: Currency };

export function DashboardViewControls({ view, onChange, filters, months }: { view: DashboardView; onChange: (view: DashboardView) => void; filters?: Filters; months: { value: string; label: string }[] }) {
  const t = useT();
  const { language } = useContext(LanguageContext);
  const tr = language === "tr";
  const [open, setOpen] = useState(false);
  const [draft, setDraft] = useState(view);
  const [scopeOptions, setScopeOptions] = useState<{ scope: string; accounts: Account[]; error?: boolean } | null>(null);
  const [retry, setRetry] = useState(0);
  const monthIndex = months.findIndex((item) => item.value === view.month);
  const draftIndex = months.findIndex((item) => item.value === draft.month);
  const initial: DashboardView = { month: months[0].value, scope: "personal", accountId: "all", currency: filters?.defaultCurrency ?? "TRY" };
  const changed = draft.month !== initial.month || draft.scope !== initial.scope || draft.accountId !== initial.accountId || draft.currency !== initial.currency;
  const scopeName = view.scope === "personal" ? t("Personal") : filters?.familyGroups.find((group) => `family:${group.id}` === view.scope)?.name ?? t("Family Group");
  const accountName = view.accountId === "all" ? t("All accounts") : t(filters?.accounts.find((account) => account.id === view.accountId)?.name ?? t("Account"));
  const sameScope = draft.scope === view.scope;
  const optionsReady = sameScope || scopeOptions?.scope === draft.scope;
  const accounts = sameScope ? filters?.accounts ?? [] : scopeOptions?.scope === draft.scope ? scopeOptions.accounts : [];
  const optionsError = !sameScope && scopeOptions?.scope === draft.scope && scopeOptions.error;

  useEffect(() => {
    if (!open || draft.scope === view.scope) return;
    const controller = new AbortController();
    const scope = draft.scope;
    // Fetch only when switching scope: account choices must match the selected family.
    const params = new URLSearchParams({ scope, account: "all" });
    void fetch(`/api/dashboard?${params}`, { cache: "no-store", signal: controller.signal }).then(async (response) => {
      if (!response.ok) throw new Error();
      const payload = await response.json() as { filters: Filters };
      if (!controller.signal.aborted) setScopeOptions({ scope, accounts: payload.filters.accounts });
    }).catch(() => { if (!controller.signal.aborted) setScopeOptions({ scope, accounts: [], error: true }); });
    return () => controller.abort();
  }, [draft.scope, open, retry, view.scope]);

  function changeOpen(next: boolean) {
    if (next) { setDraft(view); setScopeOptions(null); }
    setOpen(next);
  }

  return <section className="view-context" aria-label={t("Dashboard filters")}>
    <div className="view-period"><span><CalendarDays aria-hidden="true" /><b>{months.find((item) => item.value === view.month)?.label ?? view.month}</b></span><div>
      <Button variant="ghost" size="icon" disabled={monthIndex < 0 || monthIndex >= months.length - 1} aria-label={tr ? "Önceki ay" : localized("Previous month")} onClick={() => onChange({ ...view, month: months[monthIndex + 1].value })}><ChevronLeft /></Button>
      <Button variant="ghost" size="icon" disabled={monthIndex <= 0} aria-label={tr ? "Sonraki ay" : localized("Next month")} onClick={() => onChange({ ...view, month: months[monthIndex - 1].value })}><ChevronRight /></Button>
    </div></div>
    <div className="view-context-bottom"><div className="view-context-summary" aria-live="polite"><span title={scopeName}><UserRound aria-hidden="true" />{scopeName}</span><span title={accountName}><Landmark aria-hidden="true" />{accountName}</span><span><Coins aria-hidden="true" />{view.currency}</span></div>
      <Dialog open={open} onOpenChange={changeOpen}><DialogTrigger asChild><Button variant="outline" className="view-edit"><SlidersHorizontal data-icon="inline-start" />{tr ? "Görünüm" : localized("View")}</Button></DialogTrigger>
        <DialogContent className="view-settings-dialog">
          <DialogHeader><DialogTitle>{tr ? "Görünümü düzenle" : localized("Edit view")}</DialogTitle><DialogDescription>{tr ? "Finansal özetini nasıl görmek istersin?" : localized("How would you like to see your financial summary?")}</DialogDescription></DialogHeader>
          <div className="view-panel">
            <div className="view-month">
              <Button type="button" variant="ghost" size="icon" disabled={draftIndex < 0 || draftIndex >= months.length - 1} aria-label={tr ? "Önceki ay" : localized("Previous month")} onClick={() => setDraft((value) => ({ ...value, month: months[draftIndex + 1].value }))}><ChevronLeft /></Button>
              <div aria-live="polite"><b>{months[draftIndex]?.label ?? draft.month}</b>{draftIndex > 0 && <button type="button" onClick={() => setDraft((value) => ({ ...value, month: months[0].value }))}>{tr ? "Bu aya dön" : localized("Back to this month")}</button>}</div>
              <Button type="button" variant="ghost" size="icon" disabled={draftIndex <= 0} aria-label={tr ? "Sonraki ay" : localized("Next month")} onClick={() => setDraft((value) => ({ ...value, month: months[draftIndex - 1].value }))}><ChevronRight /></Button>
            </div>
            <fieldset><legend>{t("Scope")}</legend><div className="view-chips">{[{ id: "personal", name: t("Personal"), icon: UserRound }, ...(filters?.familyGroups ?? []).map((group) => ({ id: `family:${group.id}`, name: group.name, icon: Users }))].map(({ id, name, icon: Icon }) => <button type="button" key={id} aria-pressed={draft.scope === id} onClick={() => { if (draft.scope === id) return; setScopeOptions(null); setDraft((value) => ({ ...value, scope: id, accountId: "all" })); }}><Icon aria-hidden="true" />{name}</button>)}</div></fieldset>
            <fieldset><legend>{t("Account")}</legend>
              {!optionsReady ? <p role="status" className="view-note">{tr ? "Hesaplar yükleniyor…" : localized("Loading accounts…")}</p>
                : optionsError ? <div role="alert" className="view-note">{tr ? "Hesaplar yüklenemedi." : localized("Unable to load accounts.")}<Button variant="ghost" size="sm" onClick={() => { setScopeOptions(null); setRetry((value) => value + 1); }}>{t("Try again")}</Button></div>
                  : <div className="view-accounts">{[{ id: "all", name: t("All accounts"), currency: null as Currency | null }, ...accounts.map((account) => ({ ...account, name: t(account.name) }))].map((account) => <button type="button" key={account.id} aria-pressed={draft.accountId === account.id} onClick={() => setDraft((value) => ({ ...value, accountId: account.id, currency: account.currency ?? value.currency }))}><span>{account.id === "all" ? <Layers aria-hidden="true" /> : <Landmark aria-hidden="true" />}</span><b>{account.name}</b>{account.currency && <small>{account.currency}</small>}{draft.accountId === account.id && <Check aria-hidden="true" />}</button>)}</div>}
            </fieldset>
            <fieldset><legend>{t("Currency")}</legend><div className="view-chips">{(filters?.currencies ?? (["TRY", "EUR", "USD", "GBP"] as Currency[])).map((currency) => <button type="button" key={currency} aria-pressed={draft.currency === currency} disabled={draft.accountId !== "all"} onClick={() => setDraft((value) => ({ ...value, currency }))}><i aria-hidden="true">{symbols[currency]}</i>{currency}</button>)}</div>{draft.accountId !== "all" && <p className="view-note">{tr ? "Seçilen hesabın para birimi kullanılır." : localized("Uses the selected account’s currency.")}</p>}</fieldset>
          </div>
          <div className="view-actions">
            <Button disabled={!optionsReady || !!optionsError} onClick={() => { onChange(draft); setOpen(false); }}>{tr ? "Görünümü uygula" : localized("Apply view")}</Button>
            {changed && <button type="button" onClick={() => { setScopeOptions(null); setDraft(initial); }}>{tr ? "Varsayılana dön" : localized("Back to default")}</button>}
          </div>
        </DialogContent>
      </Dialog>
    </div>
  </section>;
}
