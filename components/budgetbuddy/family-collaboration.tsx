"use client";

import { useCallback, useEffect, useState } from "react";

import { Check, Plus, RefreshCw, ShoppingBasket, StickyNote, Target, Trash2 } from "lucide-react";

import { toast } from "@/lib/toast";

import { Button } from "@/components/ui/button";

import { Input } from "@/components/ui/input";

import { Progress } from "@/components/ui/progress";
import { localized, germanOr } from "@/lib/i18n/localized";

type Item = { id: string; name: string; quantity: string; requested_by_user_id: string; checked_at: string | null };

type SharedGoal = { id: string; name: string; progress: number; sharedByUserId: string };

type Member = { userId: string | null; name: string };

export function FamilyCollaboration({ groupId, role, members, tr }: { groupId: string; role: "owner" | "member" | "viewer"; members: Member[]; tr: boolean }) {

  const [items, setItems] = useState<Item[]>([]);

  const [sharedGoals, setSharedGoals] = useState<SharedGoal[]>([]);

  const [viewerUserId, setViewerUserId] = useState("");

  const [note, setNote] = useState("");

  const [name, setName] = useState("");

  const [quantity, setQuantity] = useState("");

  const [loading, setLoading] = useState(true);

  const [loadError, setLoadError] = useState(false);

  const [busy, setBusy] = useState(false);

  const writable = role !== "viewer" && !loading && !loadError;

  const url = `/api/family/${groupId}/shopping`;

  const memberName = (id: string) => members.find((member) => member.userId === id)?.name ?? (tr ? "Aile üyesi" : localized("Family member"));

  const reload = useCallback(async () => {

    try {

      const response = await fetch(`/api/family/${groupId}/shopping`, { cache: "no-store" });

      const data = await response.json() as { items?: Item[]; note?: string; sharedGoals?: SharedGoal[]; viewerUserId?: string };

      if (!response.ok) throw new Error();

      setItems(data.items ?? []); setNote(data.note ?? ""); setSharedGoals(data.sharedGoals ?? []); setViewerUserId(data.viewerUserId ?? ""); setLoadError(false);

    } catch { setLoadError(true); toast.error(tr ? "Aile listesi yüklenemedi." : localized("Unable to load the family list.")); }

    finally { setLoading(false); }

  }, [groupId, tr]);

  useEffect(() => { const timer = window.setTimeout(() => void reload(), 0); return () => window.clearTimeout(timer); }, [reload]);

  async function mutate(method: "POST" | "PATCH" | "DELETE", body: Record<string, unknown>, success: string) {

    setBusy(true);

    try {

      const response = await fetch(url, { method, headers: { "Content-Type": "application/json" }, body: JSON.stringify(body) });

      if (!response.ok) throw new Error();

      await reload(); toast.success(success);

      return true;

    } catch { toast.error(tr ? "İşlem tamamlanamadı. Listeyi yenileyip tekrar deneyin." : localized("Unable to update the list. Refresh and try again.")); return false; }

    finally { setBusy(false); }

  }

  const pending = items.filter((item) => !item.checked_at);

  const completed = items.filter((item) => item.checked_at);

  return <div className="family-collaboration">

    {loadError && <p role="alert" className="form-error lg:col-span-2">{tr ? "Aile listesi yüklenemedi. Yenile düğmesiyle tekrar deneyin." : localized("Unable to load the family list. Please refresh.")}</p>}

    <article className="panel family-shopping">

      <div className="flex items-start justify-between gap-3"><div><h3 className="m-0 flex items-center gap-2 text-lg font-bold"><span className="family-section-icon"><ShoppingBasket /></span>{tr ? "Ortak alışveriş listesi" : localized("Shared shopping list")}</h3><p className="mt-1 text-sm text-[var(--c-t-737c91)]">{tr ? "İhtiyaçları ekleyin, alınanları işaretleyin." : localized("Add requests and check off what has been bought.")}</p></div><Button variant="ghost" size="icon" aria-label={tr ? "Listeyi yenile" : localized("Refresh list")} onClick={() => void reload()}><RefreshCw /></Button></div>

      {writable && <form className="flex flex-wrap gap-2" onSubmit={async (event) => { event.preventDefault(); if (await mutate("POST", { name, quantity }, tr ? "Ürün eklendi." : localized("Item added."))) { setName(""); setQuantity(""); } }}><Input aria-label={tr ? "Ürün" : localized("Item")} placeholder={tr ? "Ürün adı" : localized("Item name")} value={name} maxLength={120} onChange={(event) => setName(event.target.value)} className="h-10 min-w-[150px] flex-[2] bg-[var(--c-s-ffffff)]" required /><Input aria-label={tr ? "Miktar" : localized("Quantity")} placeholder={tr ? "Miktar" : localized("Quantity")} value={quantity} maxLength={40} onChange={(event) => setQuantity(event.target.value)} className="h-10 min-w-[85px] flex-1 bg-[var(--c-s-ffffff)]" /><Button type="submit" disabled={busy || !name.trim()}><Plus />{tr ? "Ekle" : localized("Add")}</Button></form>}

      {loading ? <p className="text-sm text-[var(--c-t-737c91)]">{tr ? "Yükleniyor…" : localized("Loading…")}</p> : loadError ? null : pending.length === 0 ? <div className="family-shopping-empty"><ShoppingBasket aria-hidden="true" /><b>{tr ? "Listeniz henüz boş" : localized("Your list is empty")}</b><p>{tr ? "İlk ihtiyacınızı ekleyerek başlayın." : localized("Start by adding your first item.")}</p></div> : <ul className="space-y-2">{pending.map((item) => <li key={item.id} className="flex items-center gap-3 rounded-xl border border-[var(--c-s-e4e7ef)] p-3"><button type="button" disabled={!writable || busy} aria-label={`${item.name} ${tr ? "alındı olarak işaretle" : localized("mark bought")}`} className="grid size-7 shrink-0 place-items-center rounded-lg border border-[var(--c-s-aab4ce)] disabled:cursor-default" onClick={() => void mutate("PATCH", { itemId: item.id, checked: true }, tr ? "Alındı olarak işaretlendi." : localized("Marked bought."))} /><span className="min-w-0 flex-1"><b className="block text-sm">{item.name} {item.quantity && <span className="font-normal text-[var(--c-t-737c91)]">· {item.quantity}</span>}</b><small className="text-[var(--c-t-8b93a5)]">{memberName(item.requested_by_user_id)} {tr ? "istedi" : localized("requested")}</small></span>{(role === "owner" || item.requested_by_user_id === viewerUserId) && <button type="button" disabled={busy} aria-label={`${item.name} ${tr ? "sil" : localized("delete")}`} onClick={() => void mutate("DELETE", { itemId: item.id }, tr ? "Ürün silindi." : localized("Item removed."))}><Trash2 className="size-4 text-[var(--c-t-8991a4)]" /></button>}</li>)}</ul>}

      {completed.length > 0 && <details className="text-sm"><summary className="cursor-pointer font-semibold text-[var(--c-t-66708b)]">{tr ? `Alınanlar (${completed.length})` : germanOr(`Gekauft (${completed.length})`, `Bought (${completed.length})`)}</summary><ul className="mt-2 space-y-2">{completed.map((item) => <li key={item.id} className="flex items-center gap-3 rounded-xl bg-[var(--c-s-f5f7fb)] p-3 text-[var(--c-t-778097)]"><button type="button" disabled={!writable || busy} aria-label={`${item.name} ${tr ? "yeniden alınacak" : localized("mark needed again")}`} className="grid size-7 shrink-0 place-items-center rounded-lg bg-[var(--c-s-dfeee9)] text-emerald-700" onClick={() => void mutate("PATCH", { itemId: item.id, checked: false }, tr ? "Tekrar listeye eklendi." : localized("Moved back to needed."))}><Check className="size-4" /></button><span className="flex-1 line-through">{item.name}</span>{role === "owner" && <button type="button" disabled={busy} aria-label={`${item.name} ${tr ? "sil" : localized("delete")}`} onClick={() => void mutate("DELETE", { itemId: item.id }, tr ? "Ürün silindi." : localized("Item removed."))}><Trash2 className="size-4" /></button>}</li>)}</ul></details>}

    </article>

    <div className="family-note-and-goals">

      <article className="panel family-shopping-note"><h3><span className="family-section-icon"><StickyNote /></span>{tr ? "Alışveriş notu" : localized("Shopping note")}</h3><p className="text-sm text-[var(--c-t-737c91)]">{tr ? "Alışverişe çıkan kişi için kısa bir hatırlatma." : localized("A short reminder for whoever shops.")}</p><textarea aria-label={tr ? "Alışveriş notu" : localized("Shopping note")} value={note} onChange={(event) => setNote(event.target.value)} maxLength={2000} readOnly={!writable} rows={4} placeholder={tr ? "Örn. süt laktozsuz olsun, deterjan bitiyor…" : localized("E.g. get lactose-free milk…")} className="w-full resize-y rounded-xl border border-[var(--c-s-dfe3ed)] bg-[var(--c-s-ffffff)] p-3 text-sm outline-none focus-visible:ring-2 focus-visible:ring-[var(--c-s-7383e7)]" />{writable && <Button variant="outline" disabled={busy} onClick={() => void mutate("PATCH", { note }, tr ? "Not kaydedildi." : localized("Note saved."))}>{tr ? "Notu kaydet" : localized("Save note")}</Button>}</article>

      <article className="panel family-shared-goals"><h3><span className="family-section-icon"><Target /></span>{tr ? "Paylaşılan hedefler" : localized("Shared goals")}</h3><p className="text-sm text-[var(--c-t-737c91)]">{tr ? "Yalnızca sahibi paylaşmayı seçtiği hedeflerin ilerlemesi görünür; özel işlemler görünmez." : localized("Only opted-in goal progress is visible. Private transactions stay private.")}</p>{sharedGoals.length ? sharedGoals.map((goal) => <div key={goal.id} className="space-y-2 rounded-xl bg-[var(--c-s-f5f7fb)] p-3"><div className="flex justify-between gap-2 text-sm"><span><b>{goal.name}</b><small className="ml-2 text-[var(--c-t-8991a4)]">{memberName(goal.sharedByUserId)}</small></span><b>{goal.progress}%</b></div><Progress value={goal.progress} /></div>) : <p className="text-sm text-[var(--c-t-8991a4)]">{tr ? "Henüz paylaşılan hedef yok." : localized("No shared goals yet.")}</p>}</article>

    </div>

  </div>;

}
