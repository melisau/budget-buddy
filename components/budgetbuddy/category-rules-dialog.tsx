"use client";

import { useCallback, useContext, useEffect, useState } from "react";
import { ArrowRight, Trash2, Wand2 } from "lucide-react";
import { toast } from "@/lib/toast";
import { Button } from "@/components/ui/button";
import { Dialog, DialogContent, DialogDescription, DialogHeader, DialogTitle } from "@/components/ui/dialog";
import { Input } from "@/components/ui/input";
import { LanguageContext } from "@/components/providers/language-provider";
import { categoryDisplayName } from "@/lib/finance/category-names";
import type { TransactionKind } from "@/lib/finance/category-rules";
import { RequiredMark } from "@/components/ui/required-mark";
import { germanOr, localized } from "@/lib/i18n/localized";

type Rule = { id: string; keyword: string; type: TransactionKind; categoryId: string; categoryName: string };
type Category = { id: string; name: string; type: TransactionKind };
type Data = { available: boolean; rules: Rule[]; categories: Category[] };

const EXAMPLE_KEYWORD = "Migros";
const selectClass = "h-9 rounded-md border border-[var(--c-s-dfe3ed)] bg-[var(--c-s-ffffff)] px-3";

export function CategoryRulesDialog({ open, onOpenChange }: { open: boolean; onOpenChange: (open: boolean) => void }) {
  const { language } = useContext(LanguageContext);
  const tr = language === "tr";
  const [data, setData] = useState<Data | null>(null);
  const [loadError, setLoadError] = useState(false);
  const [busy, setBusy] = useState(false);
  const [keyword, setKeyword] = useState("");
  const [type, setType] = useState<TransactionKind>("expense");
  const [categoryId, setCategoryId] = useState("");

  const load = useCallback(async () => {
    try {
      const response = await fetch("/api/category-rules", { cache: "no-store" });
      if (!response.ok) throw new Error();
      const payload = await response.json() as Data;
      setData(payload); setLoadError(false);
      return payload;
    } catch { setLoadError(true); }
  }, []);
  // The form opens filled with an example, so it is clear what a rule looks like.
  useEffect(() => {
    if (!open) return;
    const timer = window.setTimeout(() => void load().then((payload) => {
      if (!payload?.available) return;
      const market = payload.categories.find((category) => category.type === "expense" && category.name === "Groceries");
      const used = payload.rules.some((rule) => rule.keyword.toLocaleLowerCase("tr-TR") === EXAMPLE_KEYWORD.toLocaleLowerCase("tr-TR"));
      setType("expense"); setKeyword(used || !market ? "" : EXAMPLE_KEYWORD); setCategoryId(used ? "" : market?.id ?? "");
    }), 0);
    return () => window.clearTimeout(timer);
  }, [open, load]);

  async function request(url: string, method: "POST" | "DELETE", body?: Record<string, unknown>) {
    setBusy(true);
    try {
      const response = await fetch(url, { method, headers: { "Content-Type": "application/json" }, body: body ? JSON.stringify(body) : undefined });
      if (!response.ok) { const result = await response.json().catch(() => ({})) as { error?: string }; throw new Error(result.error || "Request failed"); }
      await load(); return true;
    } catch (error) { toast.error(error instanceof Error ? error.message : (tr ? "İşlem başarısız." : localized("Action failed."))); return false; }
    finally { setBusy(false); }
  }

  async function add(event: React.FormEvent) {
    event.preventDefault();
    if (await request("/api/category-rules", "POST", { keyword, type, categoryId })) {
      setKeyword(""); setCategoryId(""); toast.success(tr ? "Kural eklendi." : localized("Rule added."));
    }
  }

  const chosen = data?.categories.find((category) => category.id === categoryId);
  const word = keyword.trim();
  const categories = (data?.categories ?? []).filter((category) => category.type === type);

  return <Dialog open={open} onOpenChange={onOpenChange}>
    <DialogContent>
      <DialogHeader>
        <DialogTitle>{tr ? "Kategori kuralları" : localized("Category rules")}</DialogTitle>
        <DialogDescription>{tr ? "Bir kez kural koy, kategoriyi her seferinde elle seçme. Yeni işlem eklerken ve CSV aktarırken çalışır; eski işlemleri değiştirmez." : localized("Set a rule once and stop choosing the category by hand. Works when adding a transaction and importing a CSV; past transactions stay as they are.")}</DialogDescription>
      </DialogHeader>
      {loadError ? <p role="alert" className="form-error">{tr ? "Kurallar yüklenemedi." : localized("Unable to load the rules.")}</p>
        : !data ? <p>{tr ? "Yükleniyor…" : localized("Loading…")}</p>
        : !data.available ? <p>{tr ? "Bu özellik henüz hazır değil." : localized("This feature is not ready yet.")}</p>
        : <>
          <form className="grid gap-3 sm:grid-cols-2" onSubmit={(event) => void add(event)}>
            <label className="grid gap-1 text-sm font-semibold sm:col-span-2"><span className="field-label">{tr ? "Açıklamada geçen sözcük" : localized("Word in the description")}<RequiredMark /></span><Input value={keyword} minLength={2} maxLength={80} required placeholder={tr ? "Örn. Migros" : localized("E.g. Migros")} onChange={(event) => setKeyword(event.target.value)} /></label>
            <label className="grid gap-1 text-sm font-semibold"><span className="field-label">{tr ? "Tür" : localized("Type")}<RequiredMark /></span><select className={selectClass} value={type} onChange={(event) => { setType(event.target.value as TransactionKind); setCategoryId(""); }}><option value="expense">{tr ? "Gider" : localized("Expense")}</option><option value="income">{tr ? "Gelir" : localized("Income")}</option></select></label>
            <label className="grid gap-1 text-sm font-semibold"><span className="field-label">{tr ? "Kategori" : localized("Category")}<RequiredMark /></span><select className={selectClass} value={categoryId} required onChange={(event) => setCategoryId(event.target.value)}><option value="">{tr ? "Seç…" : localized("Choose…")}</option>{categories.map((category) => <option key={category.id} value={category.id}>{categoryDisplayName(category.name, language)}</option>)}</select></label>
            <p className="rule-preview sm:col-span-2" aria-live="polite">{word.length >= 2 && chosen ? <><span>{tr ? `“${word} Şişli” yazan işlem` : germanOr(`Transaktion „${word} Berlin“`, `A transaction called “${word} Store”`)}</span><ArrowRight aria-hidden="true" /><b>{categoryDisplayName(chosen.name, language)}</b></> : (tr ? "Sözcüğü ve kategoriyi seç, sonucu burada gör." : localized("Choose the word and the category to see the result here."))}</p>
            <Button type="submit" disabled={busy || keyword.trim().length < 2 || !categoryId} className="sm:col-span-2"><Wand2 data-icon="inline-start" />{tr ? "Kural ekle" : localized("Add rule")}</Button>
          </form>
          {data.rules.length === 0 ? <p className="text-sm text-[var(--c-t-66708b)]">{tr ? "Henüz kural yok. Yukarıdaki örneği ekleyebilir ya da değiştirebilirsin." : localized("No rules yet. Add the example above or change it.")}</p>
            : <ul className="grid max-h-60 gap-2 overflow-y-auto">{data.rules.map((rule) => <li key={rule.id} className="flex items-center gap-2 rounded-lg border border-[var(--c-s-e6e9f2)] px-3 py-2">
              <span className="min-w-0 flex-1 truncate text-sm"><b>{rule.keyword}</b> → {categoryDisplayName(rule.categoryName, language)}<small className="ml-2 text-[var(--c-t-66708b)]">{rule.type === "income" ? (tr ? "Gelir" : localized("Income")) : (tr ? "Gider" : localized("Expense"))}</small></span>
              <Button variant="ghost" size="icon" disabled={busy} aria-label={tr ? "Kuralı sil" : localized("Delete rule")} onClick={() => void request(`/api/category-rules/${rule.id}`, "DELETE")}><Trash2 /></Button>
            </li>)}</ul>}
        </>}
    </DialogContent>
  </Dialog>;
}
