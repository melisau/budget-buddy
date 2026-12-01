"use client";

import { useContext, useEffect, useState } from "react";
import { notifyFinanceDataChanged } from "@/lib/finance/data-events";
import { zodResolver } from "@hookform/resolvers/zod";
import { useForm } from "react-hook-form";
import { toast } from "@/lib/toast";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { RequiredMark } from "@/components/ui/required-mark";
import { Minus, Plus, ReceiptText, Trash2 } from "lucide-react";
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from "@/components/ui/select";
import { transactionFormSchema, type TransactionFormValues, type TransactionInput } from "@/validations/transaction";
import { LanguageContext, useT } from "@/components/providers/language-provider";
import { titleForCategory } from "@/lib/finance/auto-title";
import { matchCategoryRule, type CategoryRule } from "@/lib/finance/category-rules";
import type { StoredTransaction, TransactionOption } from "@/types/finance";
import { todayInIstanbul } from "@/lib/notifications/rules";
import { localized } from "@/lib/i18n/localized";

const NO_ACCOUNT = "none";
const currencySymbols = { TRY: "₺", EUR: "€", USD: "$", GBP: "£" } as const;
/** Default category names shown first among the category chips. */
const QUICK_CATEGORIES = {
  expense: ["Groceries", "Dining", "Transport", "Utilities", "Entertainment", "Shopping"],
  income: ["Salary", "Freelance income", "Other income"],
} as const;

interface TransactionFormProps {
  transaction?: StoredTransaction;
  onSuccess?: () => void;
  familyGroupId?: string;
  initialDraft?: Partial<Pick<TransactionInput, "type" | "amount" | "title" | "date" | "note">>;
}

export function TransactionForm({ transaction, onSuccess, familyGroupId, initialDraft }: TransactionFormProps) {
  const t = useT();
  const { language } = useContext(LanguageContext);
  const tr = language === "tr";
  const [isSubmitting, setIsSubmitting] = useState(false);
  const [type, setType] = useState<TransactionInput["type"]>(transaction?.type ?? initialDraft?.type ?? "expense");
  const [category, setCategory] = useState(transaction?.categoryId ?? "");
  const [account, setAccount] = useState(transaction?.accountId ?? "");
  const [accounts, setAccounts] = useState<TransactionOption[]>([]);
  const [categories, setCategories] = useState<TransactionOption[]>([]);
  const [optionsError, setOptionsError] = useState<string>();
  const [rules, setRules] = useState<CategoryRule[]>([]);
  const [pickedByRule, setPickedByRule] = useState(false);
  const [hasStoredReceipt, setHasStoredReceipt] = useState(Boolean(transaction?.hasReceipt));
  const [isRemovingReceipt, setIsRemovingReceipt] = useState(false);
  /** The description last filled in from a category; the user can change or delete it. */
  const [autoTitle, setAutoTitle] = useState("");
  // Kept until a create succeeds, so a retry after a lost response is not stored twice.
  const [requestId, setRequestId] = useState(() => crypto.randomUUID());
  const form = useForm<TransactionFormValues, unknown, TransactionInput>({
    resolver: zodResolver(transactionFormSchema),
    defaultValues: {
      type: transaction?.type ?? initialDraft?.type ?? "expense",
      amount: transaction?.amount ?? initialDraft?.amount,
      title: transaction?.title ?? initialDraft?.title ?? "",
      category: transaction?.categoryId ?? "",
      account: transaction?.accountId ?? "",
      date: transaction?.transactionDate ?? initialDraft?.date ?? todayInIstanbul(),
      note: transaction?.note ?? initialDraft?.note ?? "",
    },
  });

  useEffect(() => {
    const controller = new AbortController();

    async function loadOptions() {
      try {
        const response = await fetch("/api/transactions", { signal: controller.signal });
        const payload = await response.json() as { accounts: TransactionOption[]; categories: TransactionOption[]; error?: string };
        if (!response.ok) throw new Error(payload.error);
        setAccounts(payload.accounts);
        setCategories(payload.categories);
      } catch (error) {
        if (error instanceof DOMException && error.name === "AbortError") return;
        setOptionsError(tr ? "Hesaplar ve kategoriler yüklenemedi." : localized("Unable to load accounts and categories."));
      }
    }

    void loadOptions();
    return () => controller.abort();
  }, [tr]);

  useEffect(() => {
    if (transaction) return;
    const controller = new AbortController();
    fetch("/api/category-rules", { signal: controller.signal })
      .then((response) => response.ok ? response.json() as Promise<{ available?: boolean; rules?: CategoryRule[] }> : null)
      .then((payload) => { if (payload?.available && payload.rules) setRules(payload.rules); })
      .catch(() => undefined);
    return () => controller.abort();
  }, [transaction]);

  /** Picks the category from the user's rules while they type, until they choose one themselves. */
  function applyRule(title: string, kind: TransactionInput["type"]) {
    if (transaction || (category && !pickedByRule)) return;
    const rule = matchCategoryRule(title, kind, rules);
    if (rule) {
      setCategory(rule.categoryId);
      form.setValue("category", rule.categoryId, { shouldValidate: true });
      setPickedByRule(true);
    } else if (pickedByRule) {
      setCategory("");
      form.setValue("category", "", { shouldValidate: false });
      setPickedByRule(false);
    }
  }

  function fillTitle(label: string) {
    const title = form.getValues("title");
    const next = titleForCategory(title, autoTitle, label);
    if (next === title) return;
    setAutoTitle(next);
    form.setValue("title", next, { shouldDirty: true, shouldValidate: next !== "" });
  }

  async function submit(values: TransactionInput) {
    setIsSubmitting(true);
    try {
      const response = await fetch(transaction ? `/api/transactions/${transaction.id}` : "/api/transactions", {
        method: transaction ? "PATCH" : "POST",
        headers: { "Content-Type": "application/json", ...(transaction ? {} : { "Idempotency-Key": requestId }) },
        body: JSON.stringify({ ...values, familyGroupId }),
      });
      const payload = await response.json().catch(() => ({})) as { error?: string; transaction?: StoredTransaction };
      if (!response.ok) throw new Error(payload.error);

      toast.success(transaction
        ? (tr ? "İşlem güncellendi." : localized("Transaction updated."))
        : (tr ? "İşlem başarıyla eklendi." : localized("Transaction added successfully.")));
      if (!transaction) {
        setRequestId(crypto.randomUUID());
        form.reset({ ...values, amount: undefined, title: "", note: "" });
        setCategory("");
        setAutoTitle("");
      }
      notifyFinanceDataChanged();
      onSuccess?.();
    } catch (error) {
      toast.error(error instanceof Error && error.message
        ? error.message
        : (tr ? "İşlem kaydedilemedi." : localized("Unable to save the transaction.")));
    } finally {
      setIsSubmitting(false);
    }
  }

  const titleField = form.register("title");
  /** The schema's messages are English; say them in the user's language. */
  function errorText(field: "amount" | "title" | "category" | "account" | "date" | "note") {
    const error = form.formState.errors[field];
    if (!error) return null;
    if (error.type === "too_big" && field === "title") return tr ? "Açıklama en fazla 160 karakter olabilir." : localized("Description can contain at most 160 characters.");
    const messages = {
      amount: tr ? "Sıfırdan büyük bir tutar gir." : localized("Amount must be greater than zero."),
      title: tr ? "Kısa bir açıklama yaz." : localized("Enter a short description."),
      category: tr ? "Bir kategori seç." : localized("Choose a category."),
      account: tr ? "Geçerli bir hesap seç." : localized("Choose a valid account."),
      date: tr ? "Geçerli bir tarih seç." : localized("Choose a valid date."),
      note: tr ? "Not en fazla 500 karakter olabilir." : localized("Note can contain at most 500 characters."),
    };
    return messages[field];
  }
  /** After switching income/expense the category is cleared; try the rules again for the title already typed. */
  function applyRuleAfterTypeChange(kind: TransactionInput["type"]) {
    const rule = transaction ? null : matchCategoryRule(form.getValues("title"), kind, rules);
    if (!rule) return;
    setCategory(rule.categoryId);
    form.setValue("category", rule.categoryId, { shouldValidate: true });
    setPickedByRule(true);
  }
  const accountCurrency = accounts.find((item) => item.id === account)?.currency ?? (account === transaction?.accountId ? transaction?.currency : undefined) ?? "TRY";
  const availableCategories = categories.filter((item) => !item.type || item.type === type);
  // Every category is a chip; the most common ones come first.
  const quickCategories = QUICK_CATEGORIES[type]
    .map((name) => availableCategories.find((item) => item.name === name))
    .filter((item): item is (typeof availableCategories)[number] => Boolean(item));
  const categoryOptions = [...quickCategories, ...availableCategories.filter((item) => !quickCategories.some((quickCategory) => quickCategory.id === item.id))];
  const removeStoredReceipt = async () => {
    if (!transaction) return;
    setIsRemovingReceipt(true);
    try {
      const response = await fetch(`/api/transactions/${transaction.id}/receipt`, { method: "DELETE" });
      const payload = await response.json().catch(() => ({})) as { error?: string };
      if (!response.ok) throw new Error(payload.error);
      setHasStoredReceipt(false);
      toast.success(tr ? "Fiş görseli kaldırıldı." : localized("Receipt image removed."));
    } catch (error) {
      toast.error(error instanceof Error && error.message ? error.message : (tr ? "Fiş görseli kaldırılamadı." : localized("Unable to remove receipt image.")));
    } finally { setIsRemovingReceipt(false); }
  };

  return (
    <form className="modal transaction-form" onSubmit={form.handleSubmit(submit)} noValidate>
      <fieldset className="transaction-type-picker">
        <legend>{tr ? "İşlem türünü seçin" : localized("Choose transaction type")}</legend>
        {(["expense", "income"] as const).map((value) => (
          <button
            aria-pressed={type === value}
            className={`${value} ${type === value ? "active" : ""}`}
            key={value}
            onClick={() => { setType(value); fillTitle(""); setCategory(""); setPickedByRule(false); form.setValue("type", value, { shouldValidate: true }); form.setValue("category", "", { shouldValidate: true }); applyRuleAfterTypeChange(value); }}
            type="button"
          >
            <i>{value === "expense" ? <Minus /> : <Plus />}</i>
            <span>
              <strong>{value === "expense" ? (tr ? "Gider" : localized("Expense")) : (tr ? "Gelir" : localized("Income"))}</strong>
              <small>{value === "expense" ? (tr ? "Bakiyeden düşülür" : localized("Subtracts from balance")) : (tr ? "Bakiyeye eklenir" : localized("Adds to balance"))}</small>
            </span>
          </button>
        ))}
      </fieldset>
      <p className={`transaction-type-result ${type}`} role="status">
        {type === "expense" ? (tr ? "− Bu işlem harcama olarak sayılacak." : localized("− This transaction will count as spending.")) : (tr ? "+ Bu işlem kazanç olarak sayılacak." : localized("+ This transaction will count as income."))}
      </p>

      <div className="form-grid tx-pair tx-amount-title">
      <label>
        <span className="field-label">{tr ? "Tutar" : localized("Amount")}<RequiredMark /></span>
        <Input inputMode="decimal" placeholder={`${currencySymbols[accountCurrency]} 0,00`} {...form.register("amount")} aria-invalid={!!form.formState.errors.amount} />
        {form.formState.errors.amount && <small className="field-error">{errorText("amount")}</small>}
      </label>
      <label>
        <span className="field-label">{tr ? "Açıklama" : localized("Description")}<RequiredMark /></span>
        <Input placeholder={tr ? "Haftalık market alışverişi" : localized("Weekly groceries")} {...titleField} onChange={(event) => { void titleField.onChange(event); applyRule(event.target.value, type); }} aria-invalid={!!form.formState.errors.title} />
        {form.formState.errors.title && <small className="field-error">{errorText("title")}</small>}
      </label>
      </div>
      {hasStoredReceipt && <div className="receipt-field">
        <p className="receipt-visibility"><ReceiptText />{tr ? "Bu işlemde kayıtlı bir fiş görseli var." : localized("This transaction already has a saved receipt image.")}<button type="button" disabled={isRemovingReceipt} onClick={() => void removeStoredReceipt()}><Trash2 />{isRemovingReceipt ? (tr ? "Kaldırılıyor…" : localized("Removing…")) : (tr ? "Kaldır" : localized("Remove"))}</button></p>
      </div>}
      {categoryOptions.length > 0 && <section className="category-shortcuts" aria-label={tr ? "Kategori seçimi" : localized("Category selection")}>
        <div className="category-shortcuts-heading">
          <span className="field-label">{tr ? "Kategori" : localized("Category")}<RequiredMark /></span>
          <small>{tr ? "Kaydırarak tümünü gör" : localized("Scroll to see all")}</small>
        </div>
        <div className="category-chips" role="radiogroup" aria-label={tr ? "Kategori" : localized("Category")}>
          {categoryOptions.map((item) => <button type="button" role="radio" key={item.id} aria-checked={category === item.id} className={category === item.id ? "active" : ""} onClick={() => { setCategory(item.id); setPickedByRule(false); form.setValue("category", item.id, { shouldValidate: true }); fillTitle(t(item.name)); }}>{t(item.name)}</button>)}
        </div>
        {pickedByRule && <small>{tr ? "Kategori kurallarına göre seçildi." : localized("Picked from your category rules.")}</small>}
        {form.formState.errors.category && <small className="field-error">{errorText("category")}</small>}
      </section>}
      <div className="form-grid tx-pair">
      <label>
          {tr ? "Hesap (isteğe bağlı)" : localized("Account (optional)")}
          <Select onValueChange={(value) => { const next = value === NO_ACCOUNT ? "" : value; setAccount(next); form.setValue("account", next, { shouldValidate: true }); }} value={account || NO_ACCOUNT}>
            <SelectTrigger aria-invalid={!!form.formState.errors.account}><SelectValue placeholder={tr ? "Hesap seç" : localized("Select account")} /></SelectTrigger>
            <SelectContent><SelectItem value={NO_ACCOUNT}>{tr ? "Varsayılan hesap" : localized("Default account")}</SelectItem>{accounts.map((item) => <SelectItem value={item.id} key={item.id}>{t(item.name)}</SelectItem>)}</SelectContent>
          </Select>
          {form.formState.errors.account && <small className="field-error">{errorText("account")}</small>}
      </label>
      <label>
        <span className="field-label">{tr ? "Tarih" : localized("Date")}<RequiredMark /></span>
        <Input type="date" {...form.register("date")} aria-invalid={!!form.formState.errors.date} />
        {form.formState.errors.date && <small className="field-error">{errorText("date")}</small>}
      </label>
      </div>
      <label>
        {tr ? "Not" : localized("Note")} <small>{tr ? "İsteğe bağlı" : localized("Optional")}</small>
        <Input placeholder={tr ? "İsteğe bağlı not" : localized("Optional note")} {...form.register("note")} />
        {form.formState.errors.note && <small className="field-error">{errorText("note")}</small>}
      </label>
      {optionsError && <p className="field-error" role="alert">{optionsError}</p>}
      <Button disabled={isSubmitting} type="submit">
        {isSubmitting ? (tr ? "Kaydediliyor…" : localized("Saving…")) : transaction ? (tr ? "Değişiklikleri kaydet" : localized("Save changes")) : type === "expense" ? (tr ? "− Gider ekle" : localized("− Add expense")) : (tr ? "+ Gelir ekle" : localized("+ Add income"))}
      </Button>
    </form>
  );
}
