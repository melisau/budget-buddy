"use client";

import { useCallback, useContext, useEffect, useState } from "react";
import { CakeSlice, CalendarDays, Check, CircleHelp, Copy, Ellipsis, ExternalLink, EyeOff, Gift, House, Link2, Link2Off, MessageCircle, Palette, Pencil, Plus, Share2, Snowflake, Sparkles, Star, Trash2, Users, type LucideIcon } from "lucide-react";
import { toast } from "@/lib/toast";
import { AmountInput } from "@/components/ui/amount-input";
import { Button } from "@/components/ui/button";
import { Dialog, DialogContent, DialogDescription, DialogHeader, DialogTitle } from "@/components/ui/dialog";
import { DropdownMenu, DropdownMenuContent, DropdownMenuItem, DropdownMenuLabel, DropdownMenuSeparator, DropdownMenuTrigger } from "@/components/ui/dropdown-menu";
import { Input } from "@/components/ui/input";
import { LanguageContext } from "@/components/providers/language-provider";
import { formatCurrency } from "@/lib/finance/currency";
import { daysUntil } from "@/lib/finance/recurring";
import { groupWishlists, productHost, wishlistColors, type Occasion, type WishlistColor } from "@/lib/finance/wishlist";
import { RequiredMark } from "@/components/ui/required-mark";
import type { Currency } from "@/types/finance";
import { germanOr, localeOf, localized } from "@/lib/i18n/localized";

type Group = { id: string; name: string };
type Wish = { id: string; name: string; note: string; productUrl: string | null; reserved: boolean | null; reservedByMe: boolean; price: number | null; priceCurrency: Currency | null; priority: boolean };
type List = { id: string; familyGroupId: string | null; mine: boolean; title: string; occasion: Occasion; eventDate: string | null; surprise: boolean; color: WishlistColor | null; shareToken: string | null; items: Wish[] };
type ListForm = { id: string | null; title: string; groupId: string; occasion: Occasion; eventDate: string; surprise: boolean };
type WishForm = { listId: string; itemId: string | null; name: string; note: string; productUrl: string; price: string; priority: boolean };

const occasionLabels: Record<Occasion, { tr: string; en: string; icon: LucideIcon }> = {
  birthday: { tr: "Doğum günü", en: "Birthday", icon: CakeSlice }, housewarming: { tr: "Ev hediyesi", en: "Housewarming", icon: House },
  new_year: { tr: "Yılbaşı", en: "New Year", icon: Snowflake }, other: { tr: "Diğer", en: "Other", icon: Gift },
};
const colorLabels: Record<WishlistColor, { tr: string; en: string }> = {
  blue: { tr: "Mavi", en: "Blue" }, green: { tr: "Yeşil", en: "Green" }, yellow: { tr: "Sarı", en: "Yellow" },
  orange: { tr: "Turuncu", en: "Orange" }, pink: { tr: "Pembe", en: "Pink" }, purple: { tr: "Mor", en: "Purple" },
};
const selectClass = "h-9 rounded-md border border-[var(--c-s-dfe3ed)] bg-[var(--c-s-ffffff)] px-3";
const todayLocal = () => new Intl.DateTimeFormat("en-CA", { timeZone: "Europe/Istanbul" }).format(new Date());

export function WishlistsScreen() {
  const { language } = useContext(LanguageContext);
  const tr = language === "tr";
  const [groups, setGroups] = useState<Group[]>([]);
  const [lists, setLists] = useState<List[]>([]);
  const [loading, setLoading] = useState(true);
  const [loadError, setLoadError] = useState(false);
  const [busy, setBusy] = useState(false);
  const [help, setHelp] = useState(false);
  const [listForm, setListForm] = useState<ListForm | null>(null);
  const [wishForm, setWishForm] = useState<WishForm | null>(null);
  const [sharing, setSharing] = useState<string | null>(null);

  const load = useCallback(async () => {
    try {
      const [groupsResponse, listsResponse] = await Promise.all([fetch("/api/family", { cache: "no-store" }), fetch("/api/wishlists", { cache: "no-store" })]);
      if (!groupsResponse.ok || !listsResponse.ok) throw new Error();
      const [groupsData, listsData] = await Promise.all([groupsResponse.json(), listsResponse.json()]) as [{ groups?: Group[] }, { lists?: List[] }];
      setGroups(groupsData.groups ?? []); setLists(listsData.lists ?? []); setLoadError(false);
    } catch { setLoadError(true); toast.error(tr ? "Dilek listeleri yüklenemedi." : localized("Unable to load wishlists.")); }
    finally { setLoading(false); }
  }, [tr]);
  useEffect(() => { const timer = window.setTimeout(() => void load(), 0); return () => window.clearTimeout(timer); }, [load]);

  async function send(url: string, method: "POST" | "PATCH" | "DELETE", body: Record<string, unknown>, success: string) {
    setBusy(true);
    try {
      const response = await fetch(url, { method, headers: { "Content-Type": "application/json" }, body: JSON.stringify(body) });
      if (!response.ok) { const result = await response.json().catch(() => ({})) as { error?: string }; throw new Error(result.error || "Request failed"); }
      await load(); toast.success(success); return true;
    } catch (error) { toast.error(error instanceof Error ? error.message : (tr ? "İşlem başarısız." : localized("Action failed."))); return false; }
    finally { setBusy(false); }
  }

  const shareUrl = (token: string) => (typeof window === "undefined" ? `/w/${token}` : `${window.location.origin}/w/${token}`);
  async function copyLink(token: string) {
    try { await navigator.clipboard.writeText(shareUrl(token)); toast.success(tr ? "Link kopyalandı." : localized("Link copied.")); }
    catch { toast.error(tr ? "Kopyalanamadı; linki elle seç." : localized("Could not copy; select the link manually.")); }
  }

  const today = todayLocal();
  const dateText = (value: string) => new Intl.DateTimeFormat(localeOf(language), { day: "numeric", month: "long", year: "numeric", timeZone: "UTC" }).format(new Date(`${value}T00:00:00Z`));
  const countdown = (value: string) => {
    const days = daysUntil(value, today);
    if (days < 0) return tr ? "Geçti" : localized("Past");
    if (days === 0) return tr ? "Bugün" : localized("Today");
    return tr ? `${days} gün kaldı` : germanOr(days === 1 ? "Noch 1 Tag" : `Noch ${days} Tage`, days === 1 ? "1 day left" : `${days} days left`);
  };
  const wishCount = (count: number) => tr ? `${count} dilek` : germanOr(count === 1 ? "1 Wunsch" : `${count} Wünsche`, count === 1 ? "1 wish" : `${count} wishes`);
  const occasionName = (occasion: Occasion) => tr ? occasionLabels[occasion].tr : localized(occasionLabels[occasion].en);

  const { current, past } = groupWishlists(lists, today);
  const next = current.find((list) => list.eventDate !== null);
  const shared = lists.find((list) => list.id === sharing) ?? null;
  const showHelp = help || (!loading && !loadError && lists.length === 0);

  const newList = () => setListForm({ id: null, title: "", groupId: "", occasion: "birthday", eventDate: "", surprise: true });
  async function saveList(event: React.FormEvent) {
    event.preventDefault();
    if (!listForm) return;
    const { id, title, groupId, occasion, eventDate, surprise } = listForm;
    const done = id
      ? await send(`/api/wishlists/${id}`, "PATCH", { action: "edit", title, occasion, eventDate }, tr ? "Liste güncellendi." : localized("List updated."))
      : await send("/api/wishlists", "POST", { familyGroupId: groupId, title, occasion, eventDate, surprise }, tr ? "Dilek listesi oluşturuldu." : localized("Wishlist created."));
    if (done) setListForm(null);
  }
  async function saveWish(event: React.FormEvent) {
    event.preventDefault();
    if (!wishForm) return;
    const { listId, itemId, ...fields } = wishForm;
    const done = await send(`/api/wishlists/${listId}`, "PATCH", itemId ? { action: "editItem", itemId, ...fields } : { action: "add", ...fields }, itemId ? (tr ? "Dilek güncellendi." : localized("Wish updated.")) : (tr ? "Dilek eklendi." : localized("Wish added.")));
    if (done) setWishForm(null);
  }

  function renderWish(list: List, item: Wish) {
    const host = productHost(item.productUrl);
    const taken = item.reserved === true;
    return <li key={item.id} className={`wish ${taken ? "taken" : ""}`}>
      <span className="wish-icon">{taken ? <Check aria-hidden="true" /> : <Gift aria-hidden="true" />}</span>
      <div className="wish-text">
        <b>{item.name}</b>
        {item.note && <small>{item.note}</small>}
        {(item.priority || item.price !== null || taken) && <span className="wish-tags">
          {item.priority && <span className="wish-tag top"><Star aria-hidden="true" />{tr ? "Çok istiyorum" : localized("Most wanted")}</span>}
          {item.price !== null && <span className="wish-tag">{formatCurrency(item.price, item.priceCurrency ?? "TRY", language)}</span>}
          {taken && <span className="wish-tag done">{item.reservedByMe ? (tr ? "Sen alıyorsun" : localized("You are getting this")) : (tr ? "Seçildi" : localized("Reserved"))}</span>}
        </span>}
      </div>
      <div className="wish-side">
        {item.productUrl && host && <a href={item.productUrl} target="_blank" rel="noopener noreferrer" className="wish-link">{host}<ExternalLink aria-hidden="true" /></a>}
        {list.mine ? <DropdownMenu>
          <DropdownMenuTrigger asChild><Button type="button" variant="ghost" size="icon" disabled={busy} aria-label={`${item.name}: ${tr ? "seçenekler" : localized("options")}`}><Ellipsis /></Button></DropdownMenuTrigger>
          <DropdownMenuContent align="end">
            <DropdownMenuItem onSelect={() => setWishForm({ listId: list.id, itemId: item.id, name: item.name, note: item.note, productUrl: item.productUrl ?? "", price: item.price === null ? "" : String(item.price), priority: item.priority })}><Pencil />{tr ? "Düzenle" : localized("Edit")}</DropdownMenuItem>
            <DropdownMenuSeparator />
            <DropdownMenuItem variant="destructive" onSelect={() => { if (window.confirm(tr ? "Bu dilek silinsin mi?" : localized("Delete this wish?"))) void send(`/api/wishlists/${list.id}`, "DELETE", { itemId: item.id }, tr ? "Dilek silindi." : localized("Wish removed.")); }}><Trash2 />{tr ? "Sil" : localized("Delete")}</DropdownMenuItem>
          </DropdownMenuContent>
        </DropdownMenu>
          : item.reservedByMe ? <Button size="sm" variant="outline" disabled={busy} onClick={() => void send(`/api/wishlists/${list.id}`, "PATCH", { action: "release", itemId: item.id }, tr ? "Seçim kaldırıldı." : localized("Reservation released."))}>{tr ? "Vazgeç" : localized("Release")}</Button>
            : !taken && <Button size="sm" disabled={busy} onClick={() => void send(`/api/wishlists/${list.id}`, "PATCH", { action: "reserve", itemId: item.id }, tr ? "Hediye seçildi." : localized("Gift reserved."))}>{tr ? "Ben alacağım" : localized("I'll get this")}</Button>}
      </div>
    </li>;
  }

  function renderList(list: List) {
    const Icon = occasionLabels[list.occasion].icon;
    const group = groups.find((item) => item.id === list.familyGroupId);
    const taken = list.items.some((item) => item.reserved === null) ? null : list.items.filter((item) => item.reserved).length;
    const days = list.eventDate ? daysUntil(list.eventDate, today) : null;
    const items = [...list.items].sort((a, b) => Number(b.priority) - Number(a.priority));
    return <article key={list.id} className={`wl-card ${list.color ? `tint-${list.color}` : `occasion-${list.occasion}`}`}>
      <header>
        <span className="wl-icon"><Icon aria-hidden="true" /></span>
        <div className="wl-title">
          <small>{occasionName(list.occasion)}</small>
          <h3>{list.title}</h3>
          <p>{wishCount(list.items.length)}{taken !== null && taken > 0 && ` · ${tr ? `${taken} tanesi seçildi` : germanOr(`${taken} reserviert`, `${taken} reserved`)}`}</p>
        </div>
        {list.mine && <DropdownMenu>
          <DropdownMenuTrigger asChild><Button type="button" variant="ghost" size="icon" disabled={busy} aria-label={`${list.title}: ${tr ? "liste seçenekleri" : localized("list options")}`}><Ellipsis /></Button></DropdownMenuTrigger>
          <DropdownMenuContent align="end" className="w-64">
            <DropdownMenuItem onSelect={() => setListForm({ id: list.id, title: list.title, groupId: list.familyGroupId ?? "", occasion: list.occasion, eventDate: list.eventDate ?? "", surprise: list.surprise })}><Pencil />{tr ? "Listeyi düzenle" : localized("Edit list")}</DropdownMenuItem>
            <DropdownMenuItem onSelect={() => void send(`/api/wishlists/${list.id}`, "PATCH", { action: "settings", surprise: !list.surprise }, tr ? "Görünürlük güncellendi." : localized("Visibility updated."))}><EyeOff /><span>{list.surprise ? (tr ? "Sürpriz modunu kapat" : localized("Turn off surprise mode")) : (tr ? "Sürpriz modunu aç" : localized("Turn on surprise mode"))}<small className="block text-xs text-[var(--c-t-66708b)]">{tr ? "Açıkken neyin seçildiğini sen görmezsin." : localized("While on, you do not see what was chosen.")}</small></span></DropdownMenuItem>
            <DropdownMenuSeparator />
            <DropdownMenuLabel className="flex items-center gap-2 text-xs font-normal"><Palette className="size-4" />{tr ? "Renk" : localized("Color")}</DropdownMenuLabel>
            <div className="wishlist-swatches" role="group" aria-label={tr ? "Renk" : localized("Color")}>{[null, ...wishlistColors].map((color) => {
              const name = color ? (tr ? colorLabels[color].tr : localized(colorLabels[color].en)) : (tr ? "Özel günün rengi" : localized("Occasion color"));
              return <DropdownMenuItem key={color ?? "none"} aria-label={name} title={name} className={`swatch ${color ? `tint-${color}` : ""} ${list.color === color ? "on" : ""}`} onSelect={() => void send(`/api/wishlists/${list.id}`, "PATCH", { action: "color", color }, tr ? "Renk değiştirildi." : localized("Color changed."))}>{list.color === color && <Check aria-hidden="true" />}</DropdownMenuItem>;
            })}</div>
            <DropdownMenuSeparator />
            <DropdownMenuItem variant="destructive" onSelect={() => { if (window.confirm(tr ? "Bu liste ve tüm dilekler silinsin mi?" : localized("Delete this list and all wishes?"))) void send(`/api/wishlists/${list.id}`, "DELETE", {}, tr ? "Liste silindi." : localized("List deleted.")); }}><Trash2 />{tr ? "Listeyi sil" : localized("Delete list")}</DropdownMenuItem>
          </DropdownMenuContent>
        </DropdownMenu>}
        <div className="wl-tags">
          {list.eventDate && <span className={days !== null && days >= 0 && days <= 30 ? "soon" : ""}><CalendarDays aria-hidden="true" />{dateText(list.eventDate)} · <b>{countdown(list.eventDate)}</b></span>}
          {group ? <span><Users aria-hidden="true" />{group.name}</span> : list.mine && !list.shareToken && <span><EyeOff aria-hidden="true" />{tr ? "Yalnızca sen" : localized("Only you")}</span>}
          {list.mine && list.shareToken && <span><Link2 aria-hidden="true" />{tr ? "Bağlantıyla açık" : localized("Open by link")}</span>}
          {list.mine && list.surprise && <span title={tr ? "Neyin seçildiğini sen görmezsin." : localized("You do not see what was chosen.")}><Sparkles aria-hidden="true" />{tr ? "Sürpriz" : localized("Surprise")}</span>}
        </div>
      </header>
      {items.length ? <ul>{items.map((item) => renderWish(list, item))}</ul> : <div className="wl-empty"><Gift aria-hidden="true" /><p>{list.mine ? (tr ? "İlk dileğini ekleyerek başla." : localized("Start with your first wish.")) : (tr ? "Henüz dilek eklenmemiş." : localized("No wishes added yet."))}</p></div>}
      {list.mine && <footer>
        <Button type="button" variant="secondary" onClick={() => setWishForm({ listId: list.id, itemId: null, name: "", note: "", productUrl: "", price: "", priority: false })}><Plus />{tr ? "Dilek ekle" : localized("Add wish")}</Button>
        <Button type="button" variant="outline" onClick={() => setSharing(list.id)}><Share2 />{tr ? "Paylaş" : localized("Share")}</Button>
      </footer>}
    </article>;
  }

  return <section className="wishlists-page wl-page">
    <div className="wl-top">
      <button type="button" className="recurring-help-toggle" aria-expanded={showHelp} onClick={() => setHelp(!showHelp)}><CircleHelp aria-hidden="true" />{tr ? "Nasıl çalışır?" : localized("How it works")}</button>
      <Button disabled={loading || loadError} onClick={newList}><Plus />{tr ? "Yeni liste" : localized("New list")}</Button>
    </div>
    {showHelp && <div className="panel wl-help">
      <p><Gift aria-hidden="true" /><span><b>{tr ? "Liste oluştur" : localized("Create a list")}</b>{tr ? "Doğum günün, yeni evin ya da yılbaşı için dileklerini ekle." : localized("Add wishes for your birthday, new home or New Year.")}</span></p>
      <p><Share2 aria-hidden="true" /><span><b>{tr ? "Paylaş" : localized("Share")}</b>{tr ? "Aile grubunla ya da bir bağlantıyla; bağlantıyı açanın üye olması gerekmez." : localized("With your family group or a link; people with the link need no account.")}</span></p>
      <p><Sparkles aria-hidden="true" /><span><b>{tr ? "Sürpriz kalsın" : localized("Keep the surprise")}</b>{tr ? "Aile üyeleri hediyeyi seçer, sürpriz modunda sen görmezsin." : localized("Family members choose a gift; in surprise mode you do not see it.")}</span></p>
    </div>}

    {loadError && <p role="alert" className="form-error">{tr ? "Dilek listeleri yüklenemedi. Sayfayı yenile." : localized("Unable to load wishlists. Please refresh.")}</p>}
    {loading ? <div className="panel" role="status">{tr ? "Yükleniyor…" : localized("Loading…")}</div> : loadError ? null : lists.length === 0
      ? <div className="panel empty-accounts"><Gift /><h3>{tr ? "Henüz dilek listesi yok" : localized("No wishlists yet")}</h3><p>{tr ? "İlk listeni oluştur; istersen ailenle paylaş." : localized("Create your first list and share it with family if you like.")}</p><Button onClick={newList}><Plus />{tr ? "Yeni liste" : localized("New list")}</Button></div>
      : <>
        <div className="wl-summary">
          <div className="panel"><span>{tr ? "Liste" : localized("Lists")}</span><strong>{lists.length}</strong></div>
          <div className="panel"><span>{tr ? "Dilek" : localized("Wishes")}</span><strong>{lists.reduce((sum, list) => sum + list.items.length, 0)}</strong></div>
          <div className="panel"><span>{tr ? "Sıradaki özel gün" : localized("Next occasion")}</span><strong>{next ? next.title : "—"}</strong>{next?.eventDate && <small>{dateText(next.eventDate)} · {countdown(next.eventDate)}</small>}</div>
        </div>
        {current.length > 0 && <div className="wl-grid">{current.map(renderList)}</div>}
        {past.length > 0 && <><h3 className="wl-heading">{tr ? "Geçmiş listeler" : localized("Past lists")}</h3><div className="wl-grid past">{past.map(renderList)}</div></>}
      </>}

    <Dialog open={listForm !== null} onOpenChange={(open) => { if (!open) setListForm(null); }}><DialogContent>
      <DialogHeader><DialogTitle>{listForm?.id ? (tr ? "Listeyi düzenle" : localized("Edit list")) : (tr ? "Yeni dilek listesi" : localized("New wishlist"))}</DialogTitle><DialogDescription>{tr ? "Özel günün için bir liste oluştur; istersen ailenle paylaş." : localized("Create a list for your special occasion and share it with family if you like.")}</DialogDescription></DialogHeader>
      {listForm && <form className="grid gap-4 sm:grid-cols-2" onSubmit={(event) => void saveList(event)}>
        <label className="grid gap-1 text-sm font-semibold sm:col-span-2"><span className="field-label">{tr ? "Liste adı" : localized("List name")}<RequiredMark /></span><Input value={listForm.title} minLength={2} maxLength={100} required onChange={(event) => setListForm({ ...listForm, title: event.target.value })} placeholder={tr ? "Örn. Doğum günü dileklerim" : localized("E.g. My birthday wishes")} /></label>
        <label className="grid gap-1 text-sm font-semibold"><span className="field-label">{tr ? "Özel gün" : localized("Occasion")}<RequiredMark /></span><select value={listForm.occasion} onChange={(event) => setListForm({ ...listForm, occasion: event.target.value as Occasion })} className={selectClass}>{(Object.keys(occasionLabels) as Occasion[]).map((value) => <option key={value} value={value}>{occasionName(value)}</option>)}</select></label>
        <label className="grid gap-1 text-sm font-semibold">{tr ? "Tarih (isteğe bağlı)" : localized("Date (optional)")}<Input type="date" value={listForm.eventDate} onChange={(event) => setListForm({ ...listForm, eventDate: event.target.value })} /></label>
        {!listForm.id && <>
          <label className="grid gap-1 text-sm font-semibold sm:col-span-2"><span className="field-label">{tr ? "Kimlerle paylaşılsın?" : localized("Share with")}<RequiredMark /></span><select value={listForm.groupId} onChange={(event) => setListForm({ ...listForm, groupId: event.target.value })} className={selectClass}><option value="">{tr ? "Sadece ben (kişisel)" : localized("Only me (personal)")}</option>{groups.map((group) => <option key={group.id} value={group.id}>{group.name}</option>)}</select></label>
          <label className="flex items-start gap-3 rounded-xl bg-[var(--c-s-eef0ff)] p-3 text-sm sm:col-span-2"><input type="checkbox" checked={listForm.surprise} onChange={(event) => setListForm({ ...listForm, surprise: event.target.checked })} className="mt-1" /><span><b>{tr ? "Sürpriz olsun" : localized("Keep it a surprise")}</b><small className="mt-1 block text-[var(--c-t-66708b)]">{tr ? "Hediyeyi kimin seçtiğini ve seçilip seçilmediğini sen göremezsin; diğer üyeler görür." : localized("You cannot see reservation status; other members can.")}</small></span></label>
        </>}
        <Button type="submit" disabled={busy || listForm.title.trim().length < 2} className="sm:col-span-2">{listForm.id ? (tr ? "Kaydet" : localized("Save")) : (tr ? "Liste oluştur" : localized("Create list"))}</Button>
      </form>}
    </DialogContent></Dialog>

    <Dialog open={wishForm !== null} onOpenChange={(open) => { if (!open) setWishForm(null); }}><DialogContent>
      <DialogHeader><DialogTitle>{wishForm?.itemId ? (tr ? "Dileği düzenle" : localized("Edit wish")) : (tr ? "Dilek ekle" : localized("Add wish"))}</DialogTitle><DialogDescription>{lists.find((list) => list.id === wishForm?.listId)?.title}</DialogDescription></DialogHeader>
      {wishForm && <form className="grid gap-4 sm:grid-cols-2" onSubmit={(event) => void saveWish(event)}>
        <label className="grid gap-1 text-sm font-semibold sm:col-span-2"><span className="field-label">{tr ? "Dileğin" : localized("Your wish")}<RequiredMark /></span><Input value={wishForm.name} maxLength={120} required onChange={(event) => setWishForm({ ...wishForm, name: event.target.value })} placeholder={tr ? "Örn. Kulaklık" : localized("E.g. Headphones")} /></label>
        <label className="grid gap-1 text-sm font-semibold sm:col-span-2">{tr ? "Ürün bağlantısı (isteğe bağlı)" : localized("Product link (optional)")}<Input type="url" value={wishForm.productUrl} maxLength={500} onChange={(event) => setWishForm({ ...wishForm, productUrl: event.target.value })} placeholder="https://" /></label>
        <label className="grid gap-1 text-sm font-semibold">{tr ? "Yaklaşık fiyat (isteğe bağlı)" : localized("Approximate price (optional)")}<AmountInput value={wishForm.price} onValue={(value) => setWishForm({ ...wishForm, price: value })} /></label>
        <label className="grid gap-1 text-sm font-semibold">{tr ? "Not (isteğe bağlı)" : localized("Note (optional)")}<Input value={wishForm.note} maxLength={300} onChange={(event) => setWishForm({ ...wishForm, note: event.target.value })} placeholder={tr ? "Renk, beden…" : localized("Color, size…")} /></label>
        <label className="flex items-center gap-3 rounded-xl bg-[var(--c-s-f5f7fb)] p-3 text-sm font-semibold sm:col-span-2"><input type="checkbox" checked={wishForm.priority} onChange={(event) => setWishForm({ ...wishForm, priority: event.target.checked })} /><Star className="size-4 text-[var(--c-t-b45309)]" aria-hidden="true" />{tr ? "Bunu çok istiyorum" : localized("I really want this")}</label>
        <Button type="submit" disabled={busy || !wishForm.name.trim()} className="sm:col-span-2">{wishForm.itemId ? (tr ? "Kaydet" : localized("Save")) : (tr ? "Dilek ekle" : localized("Add wish"))}</Button>
      </form>}
    </DialogContent></Dialog>

    <Dialog open={shared !== null} onOpenChange={(open) => { if (!open) setSharing(null); }}><DialogContent>
      <DialogHeader><DialogTitle>{tr ? "Listeyi paylaş" : localized("Share the list")}</DialogTitle><DialogDescription>{tr ? "Bağlantıyı alan herkes dilekleri görür, kimin ne aldığını göremez. Üyelik gerekmez." : localized("Anyone with the link sees the wishes but not who reserved what. No account needed.")}</DialogDescription></DialogHeader>
      {shared && (shared.shareToken ? <div className="wl-share">
        <div className="wl-share-link"><Link2 aria-hidden="true" /><Input readOnly aria-label={tr ? "Paylaşım linki" : localized("Share link")} value={shareUrl(shared.shareToken)} onFocus={(event) => event.currentTarget.select()} /></div>
        <div className="wl-share-actions">
          <Button type="button" onClick={() => void copyLink(shared.shareToken!)}><Copy />{tr ? "Bağlantıyı kopyala" : localized("Copy link")}</Button>
          <Button type="button" variant="outline" asChild><a href={`https://wa.me/?text=${encodeURIComponent(`${shared.title}: ${shareUrl(shared.shareToken)}`)}`} target="_blank" rel="noopener noreferrer"><MessageCircle />WhatsApp</a></Button>
        </div>
        <Button type="button" variant="ghost" disabled={busy} onClick={() => { if (window.confirm(tr ? "Paylaşım linki kapatılsın mı? Linke sahip olanlar listeyi artık göremez." : localized("Turn off the share link? People with the link will no longer see the list."))) void send(`/api/wishlists/${shared.id}/share`, "DELETE", {}, tr ? "Paylaşım kapatıldı." : localized("Sharing turned off.")); }}><Link2Off />{tr ? "Paylaşımı kapat" : localized("Turn off sharing")}</Button>
      </div> : <Button type="button" disabled={busy} onClick={() => void send(`/api/wishlists/${shared.id}/share`, "POST", {}, tr ? "Paylaşım linki oluşturuldu." : localized("Share link created."))}><Link2 />{tr ? "Bağlantı oluştur" : localized("Create link")}</Button>)}
    </DialogContent></Dialog>
  </section>;
}
