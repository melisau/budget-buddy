"use client";

import { useCallback, useContext, useEffect, useMemo, useState } from "react";
import { ArrowDownLeft, Bell, BriefcaseBusiness, Car, CircleHelp, Ellipsis, GraduationCap, HeartPulse, House, Laptop, Minus, Pause, Pencil, Play, Plus, Repeat, ShieldCheck, Trash2, TrendingUp, Users, Zap, type LucideIcon } from "lucide-react";
import { toast } from "@/lib/toast";
import { AmountInput } from "@/components/ui/amount-input";
import { Button } from "@/components/ui/button";
import { Dialog, DialogContent, DialogDescription, DialogHeader, DialogTitle } from "@/components/ui/dialog";
import { DropdownMenu, DropdownMenuContent, DropdownMenuItem, DropdownMenuSeparator, DropdownMenuTrigger } from "@/components/ui/dropdown-menu";
import { Input } from "@/components/ui/input";
import { LanguageContext } from "@/components/providers/language-provider";
import { categoryDisplayName } from "@/lib/finance/category-names";
import { brandFor, daysUntil, isSubscriptionItem, MAX_INTERVAL, reminderOptions, subscriptionPresets, summarizeRecurring, type Frequency } from "@/lib/finance/recurring";
import { BrandBadge } from "@/components/budgetbuddy/brand-badge";
import { RequiredMark } from "@/components/ui/required-mark";
import { localized, germanOr, localeOf } from "@/lib/i18n/localized";

type Item = {
  id: string; kind: "regular" | "subscription"; type: "income" | "expense"; title: string; amount: number; frequency: Frequency; interval: number;
  monthlyAmount: number; startDate: string; nextDate: string; endDate: string | null; active: boolean; reminderDays: number | null; sharedFamilyGroupId: string | null;
  categoryId: string; categoryName: string; accountId: string; accountName: string;
};
type Option = { id: string; name: string; type?: "income" | "expense" };
type Data = { available: boolean; items: Item[]; categories: Option[]; accounts: Option[]; currency: string; familyGroups?: { id: string; name: string }[] };
type Form = { id: string | null; kind: Item["kind"]; type: Item["type"]; title: string; amount: string; category: string; account: string; frequency: Frequency; interval: string; custom: boolean; startDate: string; endDate: string; reminderDays: string; sharedFamilyGroupId: string };

const selectClass = "h-9 rounded-md border border-[var(--c-s-dfe3ed)] bg-[var(--c-s-ffffff)] px-3";
const frequencyLabels: Record<Frequency, { tr: string; en: string }> = {
  weekly: { tr: "Haftalık", en: "Weekly" }, monthly: { tr: "Aylık", en: "Monthly" }, yearly: { tr: "Yıllık", en: "Yearly" },
};

/** The usual choices; anything else is "custom". */
const commonFrequencies: [Frequency, number][] = [["weekly", 1], ["monthly", 1], ["monthly", 3], ["monthly", 6], ["yearly", 1]];
const isCommon = (frequency: Frequency, interval: number) => commonFrequencies.some(([unit, count]) => unit === frequency && count === interval);
const units: Record<Frequency, { tr: string; en: string }> = { weekly: { tr: "hafta", en: "weeks" }, monthly: { tr: "ay", en: "months" }, yearly: { tr: "yıl", en: "years" } };

function frequencyText(frequency: Frequency, interval: number, tr: boolean) {
  if (interval === 1) return tr ? frequencyLabels[frequency].tr : localized(frequencyLabels[frequency].en);
  const suffix = { weekly: "haftada", monthly: "ayda", yearly: "yılda" }[frequency];
  return tr ? `${interval} ${suffix} bir` : germanOr(`Alle ${interval} ${{ weekly: "Wochen", monthly: "Monate", yearly: "Jahre" }[frequency]}`, `Every ${interval} ${units[frequency].en}`);
}

const categoryIcons: Record<string, LucideIcon> = { Housing: House, Utilities: Zap, Transport: Car, Health: HeartPulse, Education: GraduationCap, Insurance: ShieldCheck, Salary: BriefcaseBusiness, "Freelance income": Laptop, "Investment income": TrendingUp };

type QuickPick = { title: string; kind: Item["kind"]; type: Item["type"]; categoryName: string; icon?: LucideIcon };

function ItemIcon({ item }: { item: Item }) {
  if (brandFor(item.title)) return <BrandBadge name={item.title} size={22} />;
  const Icon = categoryIcons[item.categoryName] ?? (item.type === "income" ? ArrowDownLeft : Repeat);
  return <Icon aria-hidden="true" />;
}

function todayLocal() {
  return new Intl.DateTimeFormat("en-CA", { timeZone: "Europe/Istanbul" }).format(new Date());
}

export function RecurringScreen() {
  const { language } = useContext(LanguageContext);
  const tr = language === "tr";
  const [data, setData] = useState<Data | null>(null);
  const [loading, setLoading] = useState(true);
  const [loadError, setLoadError] = useState(false);
  const [busy, setBusy] = useState(false);
  const [form, setForm] = useState<Form | null>(null);
  const [formError, setFormError] = useState("");
  const [helpOpen, setHelpOpen] = useState<boolean | null>(null);

  const load = useCallback(async () => {
    try {
      const response = await fetch("/api/recurring", { cache: "no-store" });
      if (!response.ok) throw new Error();
      setData(await response.json() as Data); setLoadError(false);
    } catch { setLoadError(true); toast.error(tr ? "Düzenli ödemeler yüklenemedi." : localized("Unable to load recurring items.")); }
    finally { setLoading(false); }
  }, [tr]);
  useEffect(() => { const timer = window.setTimeout(() => void load(), 0); return () => window.clearTimeout(timer); }, [load]);

  const money = useMemo(() => {
    const formatter = new Intl.NumberFormat(localeOf(language), { style: "currency", currency: data?.currency ?? "TRY" });
    return (value: number) => formatter.format(value);
  }, [language, data?.currency]);
  const today = todayLocal();
  // The year is only shown when it is not the current one.
  const dateText = (value: string) => new Intl.DateTimeFormat(localeOf(language), { day: "numeric", month: "long", year: value.slice(0, 4) === today.slice(0, 4) ? undefined : "numeric", timeZone: "UTC" }).format(new Date(`${value}T00:00:00Z`));

  const items = data?.items ?? [];
  const subscriptions = items.filter(isSubscriptionItem);
  const regular = items.filter((item) => !isSubscriptionItem(item));
  const summary = summarizeRecurring(items);
  const subscriptionTotal = summarizeRecurring(subscriptions).expense;
  // Brands that are already on the list are not offered again.
  const presets = subscriptionPresets.filter((name) => !items.some((item) => brandFor(item.title)?.name === name));
  const quickPicks: QuickPick[] = [
    { title: tr ? "Kira" : localized("Rent"), kind: "regular", type: "expense", categoryName: "Housing", icon: House },
    ...presets.map((name): QuickPick => ({ title: name, kind: "subscription", type: "expense", categoryName: "Subscriptions" })),
    { title: tr ? "Maaş" : localized("Salary"), kind: "regular", type: "income", categoryName: "Salary", icon: BriefcaseBusiness },
    { title: tr ? "Kira geliri" : localized("Rental income"), kind: "regular", type: "income", categoryName: "Other income", icon: House },
    { title: tr ? "Serbest çalışma" : localized("Freelance work"), kind: "regular", type: "income", categoryName: "Freelance income", icon: Laptop },
    { title: tr ? "Yatırım geliri" : localized("Investment income"), kind: "regular", type: "income", categoryName: "Investment income", icon: TrendingUp },
  ];
  const categoryId = (pick: QuickPick) => data?.categories.find((category) => category.type === pick.type && category.name === pick.categoryName)?.id ?? "";
  const subscriptionCategory = data?.categories.find((category) => category.type === "expense" && category.name === "Subscriptions")?.id ?? "";
  const isPicked = (pick: QuickPick) => form !== null && form.kind === pick.kind && form.type === pick.type && form.title === pick.title;
  const ready = !loading && !loadError && data?.available === true;
  const showHelp = helpOpen ?? (ready && items.length === 0);

  function openNew(pick?: QuickPick, kind: Item["kind"] = pick?.kind ?? "regular") {
    setFormError("");
    setForm({ id: null, kind, type: pick?.type ?? "expense", title: pick?.title ?? "", amount: "", category: pick ? categoryId(pick) : kind === "subscription" ? subscriptionCategory : "", account: "", frequency: "monthly", interval: "1", custom: false, startDate: todayLocal(), endDate: "", reminderDays: "", sharedFamilyGroupId: "" });
  }
  function openEdit(item: Item) {
    setFormError("");
    setForm({ id: item.id, kind: item.kind, type: item.type, title: item.title, amount: String(item.amount), category: item.categoryId, account: item.accountId, frequency: item.frequency, interval: String(item.interval), custom: !isCommon(item.frequency, item.interval), startDate: item.startDate, endDate: item.endDate ?? "", reminderDays: item.reminderDays === null ? "" : String(item.reminderDays), sharedFamilyGroupId: item.sharedFamilyGroupId ?? "" });
  }

  /** Picks a suggestion in the open form, or unpicks it. */
  function applyPick(pick: QuickPick) {
    if (!form) return;
    if (isPicked(pick)) { setForm({ ...form, title: "", category: form.kind === "subscription" ? subscriptionCategory : "" }); return; }
    setForm({ ...form, kind: pick.kind, type: pick.type, title: pick.title, category: categoryId(pick) });
  }

  /** Income is never a subscription; a suggested name does not carry over to the other type. */
  function changeType(type: Item["type"]) {
    if (!form || form.type === type) return;
    setForm({ ...form, type, kind: "regular", category: "", title: !form.id && quickPicks.some(isPicked) ? "" : form.title });
  }

  function pickButton(pick: QuickPick, onClick: () => void, pressed?: boolean) {
    const Icon = pick.icon;
    return <button type="button" key={`${pick.type}-${pick.title}`} aria-pressed={pressed} onClick={onClick}><i>{Icon ? <Icon aria-hidden="true" /> : <BrandBadge name={pick.title} size={18} />}</i>{pick.title}</button>;
  }

  async function send(url: string, method: "POST" | "PATCH" | "DELETE", body: Record<string, unknown> | undefined, success: string) {
    setBusy(true);
    try {
      const response = await fetch(url, { method, headers: { "Content-Type": "application/json" }, body: body ? JSON.stringify(body) : undefined });
      if (!response.ok) { const result = await response.json().catch(() => ({})) as { error?: string }; throw new Error(result.error || "Request failed"); }
      await load(); toast.success(success); return true;
    } catch (error) { toast.error(error instanceof Error ? error.message : (tr ? "İşlem başarısız." : localized("Action failed."))); return false; }
    finally { setBusy(false); }
  }

  async function submit(event: React.FormEvent) {
    event.preventDefault();
    if (!form) return;
    if (!(Number(form.amount) > 0)) { setFormError(tr ? "Geçerli bir tutar gir." : localized("Enter a valid amount.")); return; }
    if (!form.category) { setFormError(tr ? "Bir kategori seç." : localized("Choose a category.")); return; }
    const body = { kind: form.kind, type: form.type, title: form.title, amount: form.amount, category: form.category, account: form.account, frequency: form.frequency, interval: form.interval, startDate: form.startDate, endDate: form.endDate, reminderDays: form.reminderDays, sharedFamilyGroupId: form.sharedFamilyGroupId };
    const done = form.id
      ? await send(`/api/recurring/${form.id}`, "PATCH", body, tr ? "Güncellendi." : localized("Updated."))
      : await send("/api/recurring", "POST", body, tr ? "Eklendi." : localized("Added."));
    if (done) setForm(null);
  }

  const formCategories = (data?.categories ?? []).filter((category) => category.type === form?.type);

  function dueBadge(item: Item) {
    if (!item.active) return <span className="recurring-badge">{tr ? "Duraklatıldı" : localized("Paused")}</span>;
    const days = daysUntil(item.nextDate, today);
    if (days > 7) return null;
    const label = days < 0 ? (tr ? "Onay bekliyor" : localized("Waiting for confirmation"))
      : days === 0 ? (tr ? "Bugün" : localized("Today"))
        : tr ? `${days} gün kaldı` : germanOr(days === 1 ? "Noch 1 Tag" : `Noch ${days} Tage`, days === 1 ? "1 day left" : `${days} days left`);
    return <span className="recurring-badge soon">{label}</span>;
  }

  function renderItem(item: Item) {
    return <li key={item.id} className={`recurring-row ${item.active ? "" : "paused"}`}>
      <span className={`recurring-icon ${item.type}`}><ItemIcon item={item} /></span>
      <div className="recurring-name">
        <b>{item.title}</b>
        <small>{frequencyText(item.frequency, item.interval, tr)}{item.categoryName && ` · ${categoryDisplayName(item.categoryName, language)}`}</small>
        {item.reminderDays !== null && <small><Bell aria-hidden="true" />{reminderLabel(item.reminderDays, tr)}</small>}
        {item.sharedFamilyGroupId && <small><Users aria-hidden="true" />{tr ? "Ailede görünür" : localized("Visible to family")}: {data?.familyGroups?.find((group) => group.id === item.sharedFamilyGroupId)?.name ?? ""}</small>}
      </div>
      <div className="recurring-date">{item.active && <span><span className="sr-only">{tr ? "Sonraki" : localized("Next")}: </span>{dateText(item.nextDate)}</span>}{dueBadge(item)}</div>
      <div className="recurring-amount">
        <b className={item.type}>{item.type === "income" ? "+" : "−"}{money(item.amount)}</b>
        {(item.frequency !== "monthly" || item.interval !== 1) && <small>{tr ? "aylık" : localized("monthly")} {money(item.monthlyAmount)}</small>}
      </div>
      <DropdownMenu>
        <DropdownMenuTrigger asChild><Button variant="ghost" size="icon" disabled={busy} aria-label={`${item.title}: ${tr ? "diğer işlemler" : localized("more actions")}`}><Ellipsis /></Button></DropdownMenuTrigger>
        <DropdownMenuContent align="end">
          <DropdownMenuItem onSelect={() => void send(`/api/recurring/${item.id}`, "PATCH", { active: !item.active }, item.active ? (tr ? "Duraklatıldı." : localized("Paused.")) : (tr ? "Devam ediyor." : localized("Resumed.")))}>{item.active ? <Pause /> : <Play />}{item.active ? (tr ? "Duraklat" : localized("Pause")) : (tr ? "Devam ettir" : localized("Resume"))}</DropdownMenuItem>
          <DropdownMenuItem onSelect={() => openEdit(item)}><Pencil />{tr ? "Düzenle" : localized("Edit")}</DropdownMenuItem>
          <DropdownMenuSeparator />
          <DropdownMenuItem variant="destructive" onSelect={() => { if (window.confirm(tr ? "Silinsin mi? Daha önce oluşan işlemler kalır." : localized("Delete this? Transactions it already created stay."))) void send(`/api/recurring/${item.id}`, "DELETE", undefined, tr ? "Silindi." : localized("Deleted.")); }}><Trash2 />{tr ? "Sil" : localized("Delete")}</DropdownMenuItem>
        </DropdownMenuContent>
      </DropdownMenu>
    </li>;
  }

  const activeCount = (count: number) => tr ? `${count} aktif kayıt` : germanOr(`${count} aktiv`, `${count} active`);

  return <section className="recurring-page">
    <div className="recurring-top">
      <button type="button" className="recurring-help-toggle" aria-expanded={showHelp} onClick={() => setHelpOpen(!showHelp)}><CircleHelp aria-hidden="true" />{tr ? "Nasıl çalışır?" : localized("How it works")}</button>
      <div className="recurring-add"><Button disabled={!ready} onClick={() => openNew(undefined, "subscription")}><Plus />{tr ? "Abonelik ekle" : localized("Add subscription")}</Button><Button variant="outline" disabled={!ready} onClick={() => openNew()}><Plus />{tr ? "Gelir / gider ekle" : localized("Add income / expense")}</Button></div>
    </div>
    {showHelp && <div className="instructions-help panel">
      <div>
        <h2>{tr ? "Düzenli ödeme ve gelirlerini bir kez gir, gerisini biz hatırlayalım" : localized("Enter regular payments and income once; we keep track")}</h2>
        <ul>
          <li><b>{tr ? "Gelir / gider ekle" : localized("Add income / expense")}</b>{tr ? " · Kira, maaş, fatura gibi düzenli aralıklarla tekrarlanan bir gelir veya gideri gir." : localized(" · Enter income or an expense that repeats at regular intervals: rent, salary, bills.")}</li>
          <li><b>{tr ? "Tarihi gelince" : localized("When it is due")}</b>{tr ? " · İşlem kendiliğinden kaydedilir. Hatırlatma seçersen kaydedilmez; bildirimden “Ödedim” ya da “Bu sefer ödemedim” dersin." : localized(" · It is recorded automatically. With a reminder, you confirm “Paid” or “Not this time” instead.")}</li>
          <li><b>{tr ? "Abonelikler" : localized("Subscriptions")}</b>{tr ? " · “Abonelik ekle”ye bas; Netflix, Spotify gibi servisleri tek dokunuşla seç." : localized(" · Press “Add subscription” and pick services like Netflix or Spotify with one tap.")}</li>
        </ul>
      </div>
    </div>}

    {loadError && <p role="alert" className="form-error">{tr ? "Yüklenemedi. Sayfayı yenileyip tekrar deneyin." : localized("Unable to load. Please refresh.")}</p>}
    {loading ? <div className="panel">{tr ? "Yükleniyor…" : localized("Loading…")}</div> : loadError ? null : !data?.available ? <div className="panel empty-accounts"><Repeat /><h3>{tr ? "Bu özellik henüz hazır değil" : localized("This feature is not ready yet")}</h3><p>{tr ? "Kısa süre içinde kullanıma açılacak." : localized("It will be available shortly.")}</p></div> : <>
      {items.length === 0 ? <div className="panel empty-accounts"><Repeat /><h3>{tr ? "Henüz düzenli ödemen yok" : localized("No recurring payments yet")}</h3><p>{tr ? "Yukarıdan ekle ya da aşağıdan bir öneriye dokun." : localized("Add one above or tap a suggestion below.")}</p>
        <div className="recurring-presets" role="group" aria-label={tr ? "Hızlı ekle" : localized("Quick add")}>{quickPicks.map((pick) => pickButton(pick, () => openNew(pick)))}</div>
      </div> : <>
        <div className="recurring-summary">
          <div className="panel"><span>{tr ? "Aylık gider" : localized("Monthly expenses")}</span><strong className={summary.expense > 0 ? "expense" : ""}>{money(summary.expense)}</strong><small>{activeCount(summary.expenseCount)}</small></div>
          <div className="panel"><span>{tr ? "Aylık gelir" : localized("Monthly income")}</span><strong className={summary.income > 0 ? "income" : ""}>{money(summary.income)}</strong><small>{activeCount(summary.incomeCount)}</small></div>
          <div className="panel"><span>{tr ? "Sıradaki ödeme" : localized("Next payment")}</span><strong>{summary.next ? money(summary.next.amount) : "—"}</strong><small>{summary.next ? `${summary.next.title} · ${dateText(summary.next.nextDate)}` : (tr ? "Yaklaşan ödeme yok" : localized("No upcoming payments"))}</small></div>
        </div>

        <div className="recurring-heading"><h3>{tr ? "Abonelikler" : localized("Subscriptions")}</h3>{subscriptions.length > 0 && <small>{tr ? "Aylık" : localized("Monthly")} {money(subscriptionTotal)} · {tr ? "Yıllık" : localized("Yearly")} {money(subscriptionTotal * 12)}</small>}</div>
        {subscriptions.length === 0 ? <p className="recurring-empty panel">{tr ? "Henüz aboneliğin yok." : localized("No subscriptions yet.")}</p> : <ul className="recurring-list panel">{subscriptions.map(renderItem)}</ul>}

        <div className="recurring-heading"><h3>{tr ? "Düzenli gelir ve giderler" : localized("Regular income and expenses")}</h3></div>
        {regular.length === 0 ? <p className="recurring-empty panel">{tr ? "Kira, maaş, fatura gibi kayıtların burada görünür." : localized("Rent, salary, bills and similar items appear here.")}</p> : <ul className="recurring-list panel">{regular.map(renderItem)}</ul>}
      </>}
    </>}

    <Dialog open={form !== null} onOpenChange={(open) => { if (!open) setForm(null); }}>
      <DialogContent className="max-h-[90dvh] overflow-y-auto"><DialogHeader><DialogTitle>{form?.id ? (tr ? "Düzenle" : localized("Edit")) : form?.kind === "subscription" ? (tr ? "Yeni abonelik" : localized("New subscription")) : (tr ? "Yeni düzenli gelir / gider" : localized("New recurring income / expense"))}</DialogTitle><DialogDescription>{tr ? "Geçmiş tarihler için işlem oluşturulmaz; ilk kayıt bugünden sonraki ilk tarihte yapılır." : localized("No transactions are created for past dates; the first one is recorded on the first date from today on.")}</DialogDescription></DialogHeader>
        {form && <form className="grid min-w-0 gap-4 sm:grid-cols-2" onSubmit={(event) => void submit(event)}>
          {form.kind !== "subscription" && <fieldset className="transaction-type-picker sm:col-span-2"><legend>{tr ? "Tür" : localized("Type")}</legend>{(["expense", "income"] as const).map((value) => <button type="button" key={value} aria-pressed={form.type === value} className={`${value} ${form.type === value ? "active" : ""}`} onClick={() => changeType(value)}><i>{value === "expense" ? <Minus /> : <Plus />}</i><span><strong>{value === "expense" ? (tr ? "Gider" : localized("Expense")) : (tr ? "Gelir" : localized("Income"))}</strong><small>{value === "expense" ? (tr ? "Kira, fatura…" : localized("Rent, bill…")) : (tr ? "Maaş, kira geliri…" : localized("Salary, rent income…"))}</small></span></button>)}</fieldset>}
          {!form.id && <div className="grid min-w-0 gap-2 sm:col-span-2"><span className="text-sm font-semibold">{tr ? "Hızlı seç" : localized("Quick pick")}</span><div className="recurring-presets" role="group" aria-label={tr ? "Hızlı seç" : localized("Quick pick")}>{quickPicks.filter((pick) => pick.type === form.type && pick.kind === form.kind).map((pick) => pickButton(pick, () => applyPick(pick), isPicked(pick)))}</div></div>}
          <label className="grid gap-1 text-sm font-semibold sm:col-span-2"><span className="field-label">{tr ? "Ad" : localized("Name")}<RequiredMark /></span><Input value={form.title} minLength={2} maxLength={120} required onChange={(event) => setForm({ ...form, title: event.target.value })} placeholder={form.kind === "subscription" ? "Netflix" : (tr ? "Örn. Ev kirası" : localized("E.g. Apartment rent"))} /></label>
          <label className="grid gap-1 text-sm font-semibold"><span className="field-label">{tr ? "Tutar" : localized("Amount")}<RequiredMark /></span><AmountInput required value={form.amount} onValue={(value) => setForm({ ...form, amount: value })} /></label>
          <label className="grid gap-1 text-sm font-semibold"><span className="field-label">{tr ? "Ne sıklıkla?" : localized("How often?")}<RequiredMark /></span><select className={selectClass} value={form.custom ? "custom" : `${form.frequency}:${form.interval}`} onChange={(event) => { if (event.target.value === "custom") { setForm({ ...form, custom: true, frequency: "monthly", interval: "2" }); return; } const [frequency, interval] = event.target.value.split(":"); setForm({ ...form, custom: false, frequency: frequency as Frequency, interval }); }}>{commonFrequencies.map(([frequency, interval]) => <option key={`${frequency}:${interval}`} value={`${frequency}:${interval}`}>{frequencyText(frequency, interval, tr)}</option>)}<option value="custom">{tr ? "Özel…" : localized("Custom…")}</option></select></label>
          {form.custom && <div className="grid grid-cols-2 gap-4 sm:col-span-2"><label className="grid gap-1 text-sm font-semibold">{tr ? "Kaçta bir?" : localized("Every")}<Input type="number" inputMode="numeric" min="1" max={MAX_INTERVAL} step="1" required value={form.interval} onChange={(event) => setForm({ ...form, interval: event.target.value })} /></label><label className="grid gap-1 text-sm font-semibold">{tr ? "Birim" : localized("Unit")}<select className={selectClass} value={form.frequency} onChange={(event) => setForm({ ...form, frequency: event.target.value as Frequency })}>{(Object.keys(units) as Frequency[]).map((value) => <option key={value} value={value}>{tr ? units[value].tr : localized(units[value].en)}</option>)}</select></label></div>}
          <label className="grid gap-1 text-sm font-semibold"><span className="field-label">{tr ? "İlk / sonraki ödeme tarihi" : localized("First / next payment date")}<RequiredMark /></span><Input type="date" required value={form.startDate} onChange={(event) => setForm({ ...form, startDate: event.target.value })} /></label>
          <label className="grid gap-1 text-sm font-semibold">{tr ? "Bitiş tarihi (isteğe bağlı)" : localized("End date (optional)")}<Input type="date" value={form.endDate} min={form.startDate} onChange={(event) => setForm({ ...form, endDate: event.target.value })} /></label>
          <label className="grid gap-1 text-sm font-semibold sm:col-span-2">{tr ? "Hatırlatma" : localized("Reminder")}<select className={selectClass} value={form.reminderDays} onChange={(event) => setForm({ ...form, reminderDays: event.target.value })}><option value="">{tr ? "Hatırlatma yok (otomatik kaydedilir)" : localized("No reminder (recorded automatically)")}</option>{reminderOptions.map((days) => <option key={days} value={days}>{reminderLabel(days, tr)}</option>)}</select>{form.reminderDays !== "" && <small className="font-normal text-[var(--c-t-66708b)]">{tr ? "Ödeme günü gelince otomatik kaydedilmez; bildirimden “Ödedim” veya “Bu sefer ödemedim” seçersin." : localized("It is not recorded automatically; you mark it as paid or skipped from the reminder.")}</small>}</label>
          {(data?.familyGroups?.length ?? 0) > 0 && <label className="grid gap-1 text-sm font-semibold sm:col-span-2">{tr ? "Aileyle paylaş" : localized("Share with family")}<select className={selectClass} value={form.sharedFamilyGroupId} onChange={(event) => setForm({ ...form, sharedFamilyGroupId: event.target.value })}><option value="">{tr ? "Paylaşma (yalnızca sen görürsün)" : localized("Don't share (only you)")}</option>{data!.familyGroups!.map((group) => <option key={group.id} value={group.id}>{group.name}</option>)}</select><small className="font-normal text-[var(--c-t-66708b)]">{tr ? "Seçersen bu ödeme, aile sayfasındaki “Yaklaşan ödemeler”de adınla, tutarı ve tarihiyle görünür. İşlemlerin görünmez." : localized("If chosen, this payment appears under Upcoming payments on the family page with your name, amount and date. Your transactions stay private.")}</small></label>}
          <label className="grid gap-1 text-sm font-semibold"><span className="field-label">{tr ? "Kategori" : localized("Category")}<RequiredMark /></span><select className={selectClass} value={form.category} required onChange={(event) => setForm({ ...form, category: event.target.value })}><option value="">{tr ? "Seç…" : localized("Choose…")}</option>{formCategories.map((category) => <option key={category.id} value={category.id}>{categoryDisplayName(category.name, language)}</option>)}</select></label>
          <label className="grid gap-1 text-sm font-semibold">{tr ? "Hesap (isteğe bağlı)" : localized("Account (optional)")}<select className={selectClass} value={form.account} onChange={(event) => setForm({ ...form, account: event.target.value })}><option value="">{tr ? "Varsayılan hesap" : localized("Default account")}</option>{(data?.accounts ?? []).map((account) => <option key={account.id} value={account.id}>{account.name}</option>)}</select></label>
          {formError && <p role="alert" className="form-error sm:col-span-2">{formError}</p>}
          <Button type="submit" disabled={busy} className="sm:col-span-2">{form.id ? (tr ? "Kaydet" : localized("Save")) : (tr ? "Ekle" : localized("Add"))}</Button>
        </form>}
      </DialogContent>
    </Dialog>
  </section>;
}

function reminderLabel(days: number, tr: boolean) {
  if (days === 0) return tr ? "Ödeme günü hatırlat" : localized("Remind on the day");
  if (days === 7) return tr ? "1 hafta önce hatırlat" : localized("Remind 1 week before");
  return tr ? `${days} gün önce hatırlat` : germanOr(`${days} ${days === 1 ? "Tag" : "Tage"} vorher erinnern`, `Remind ${days} day${days === 1 ? "" : "s"} before`);
}
