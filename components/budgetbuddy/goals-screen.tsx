"use client";

import { useContext, useEffect, useState } from "react";
import { useFinanceDataVersion } from "@/lib/finance/data-events";
import { CheckCircle2, Ellipsis, Pencil, Plus, Target, Trash2, Users } from "lucide-react";
import { toast } from "sonner";
import { LanguageContext, useT } from "@/components/providers/language-provider";
import { formatCurrency } from "@/lib/finance/currency";
import type { Currency } from "@/types/finance";
import { Button } from "@/components/ui/button";
import { DropdownMenu, DropdownMenuContent, DropdownMenuItem, DropdownMenuLabel, DropdownMenuSeparator, DropdownMenuTrigger } from "@/components/ui/dropdown-menu";
import { Input } from "@/components/ui/input";
import { Progress } from "@/components/ui/progress";
import { Dialog, DialogContent, DialogDescription, DialogHeader, DialogTitle } from "@/components/ui/dialog";
import { AlertDialog, AlertDialogAction, AlertDialogCancel, AlertDialogContent, AlertDialogDescription, AlertDialogFooter, AlertDialogHeader, AlertDialogTitle } from "@/components/ui/alert-dialog";
import { AllowancePlan } from "@/components/budgetbuddy/allowance-plan";
import { RequiredMark } from "@/components/ui/required-mark";
import { PlansTabs } from "@/components/budgetbuddy/plans-tabs";
import { daysLeft, goalRemaining, monthlyNeeded, sortGoals, summarizeGoals } from "@/lib/finance/goal-math";
import { localized, germanOr, localeOf } from "@/lib/i18n/localized";

type Goal = { id: string; name: string; target_amount: number; current_amount: number; deadline: string | null; sharedFamilyGroupIds?: string[] };
type GoalDraft = { name: string; targetAmount: string; deadline: string };
const emptyDraft: GoalDraft = { name: "", targetAmount: "", deadline: "" };

export function GoalsScreen() {
  const t = useT(); const { language } = useContext(LanguageContext); const tr = language === "tr";
  const [goals, setGoals] = useState<Goal[]>([]); const [currency, setCurrency] = useState<Currency>("TRY"); const [loading, setLoading] = useState(true); const [saving, setSaving] = useState(false); const [error, setError] = useState<string | null>(null);
  const [editorOpen, setEditorOpen] = useState(false); const [editing, setEditing] = useState<Goal | null>(null); const [draft, setDraft] = useState<GoalDraft>(emptyDraft);
  const [progressGoal, setProgressGoal] = useState<Goal | null>(null); const [progressAmount, setProgressAmount] = useState(""); const [deleteGoal, setDeleteGoal] = useState<Goal | null>(null);
  const [familyGroups, setFamilyGroups] = useState<{ id: string; name: string }[]>([]);

  const dataVersion = useFinanceDataVersion();
  useEffect(() => { let active = true; void fetch("/api/goals", { cache: "no-store" }).then(async (response) => { const payload = await response.json() as { goals?: Goal[]; currency?: Currency; error?: string }; if (!response.ok) throw new Error(payload.error); if (active) { setGoals(payload.goals ?? []); setCurrency(payload.currency ?? "TRY"); } }).catch(() => { if (active) setError(tr ? "Hedefler yüklenemedi. Lütfen tekrar deneyin." : localized("Unable to load goals. Please try again.")); }).finally(() => { if (active) setLoading(false); }); return () => { active = false; }; }, [dataVersion, tr]);
  useEffect(() => { void fetch("/api/family", { cache: "no-store" }).then(async (response) => response.ok ? await response.json() as { groups?: { id: string; name: string }[] } : null).then((data) => setFamilyGroups(data?.groups ?? [])).catch(() => undefined); if (new URLSearchParams(window.location.search).get("create") === "1") { const timer = window.setTimeout(() => setEditorOpen(true), 0); return () => window.clearTimeout(timer); } }, []);
  const openCreate = () => { setEditing(null); setDraft(emptyDraft); setEditorOpen(true); };
  const openEdit = (goal: Goal) => { setEditing(goal); setDraft({ name: goal.name, targetAmount: String(goal.target_amount), deadline: goal.deadline ?? "" }); setEditorOpen(true); };
  const replaceGoal = (goal: Goal) => setGoals((current) => current.map((item) => item.id === goal.id ? { ...goal, sharedFamilyGroupIds: item.sharedFamilyGroupIds } : item));
  const toggleShare = async (goal: Goal, familyGroupId: string) => { const shared = !(goal.sharedFamilyGroupIds ?? []).includes(familyGroupId); try { const response = await fetch(`/api/goals/${goal.id}/share`, { method: "PUT", headers: { "Content-Type": "application/json" }, body: JSON.stringify({ familyGroupId, shared }) }); if (!response.ok) throw new Error(); setGoals((current) => current.map((item) => item.id === goal.id ? { ...item, sharedFamilyGroupIds: shared ? [...(item.sharedFamilyGroupIds ?? []), familyGroupId] : (item.sharedFamilyGroupIds ?? []).filter((id) => id !== familyGroupId) } : item)); toast.success(shared ? (tr ? "Hedef ilerlemesi paylaşıldı." : localized("Goal progress shared.")) : (tr ? "Paylaşım kapatıldı." : localized("Sharing stopped."))); } catch { toast.error(tr ? "Paylaşım değiştirilemedi." : localized("Unable to change sharing.")); } };
  const saveGoal = async () => { setSaving(true); setError(null); try { const response = await fetch(editing ? `/api/goals/${editing.id}` : "/api/goals", { method: editing ? "PATCH" : "POST", headers: { "Content-Type": "application/json" }, body: JSON.stringify(draft) }); const payload = await response.json() as { goal?: Goal; error?: string }; if (!response.ok || !payload.goal) throw new Error(); if (editing) replaceGoal(payload.goal); else setGoals((current) => [payload.goal!, ...current]); setEditorOpen(false); toast.success(tr ? "Hedef kaydedildi." : localized("Goal saved.")); } catch { const message = tr ? "Hedef kaydedilemedi. Alanları kontrol edip tekrar deneyin." : localized("Unable to save the goal. Check the fields and try again."); setError(message); toast.error(message); } finally { setSaving(false); } };
  const updateProgress = async (complete = false) => { if (!progressGoal) return; setSaving(true); try { const response = await fetch(`/api/goals/${progressGoal.id}`, { method: "PATCH", headers: { "Content-Type": "application/json" }, body: JSON.stringify(complete ? { currentAmount: progressGoal.target_amount } : { addAmount: progressAmount }) }); const payload = await response.json() as { goal?: Goal; error?: string }; if (!response.ok || !payload.goal) throw new Error(); replaceGoal(payload.goal); setProgressGoal(null); setProgressAmount(""); toast.success(complete ? (tr ? "Hedef tamamlandı." : localized("Goal completed.")) : (tr ? "İlerleme eklendi." : localized("Progress added."))); } catch { toast.error(tr ? "Hedef ilerlemesi güncellenemedi. Lütfen tekrar deneyin." : localized("Unable to update goal progress. Please try again.")); } finally { setSaving(false); } };
  const remove = async () => { if (!deleteGoal) return; const response = await fetch(`/api/goals/${deleteGoal.id}`, { method: "DELETE" }); if (!response.ok) { toast.error(tr ? "Hedef silinemedi." : localized("Unable to delete the goal.")); return; } setGoals((current) => current.filter((item) => item.id !== deleteGoal.id)); setDeleteGoal(null); toast.success(tr ? "Hedef silindi." : localized("Goal deleted.")); };
  const [planSavings, setPlanSavings] = useState(0);
  const formatDate = (value: string | null) => value ? new Intl.DateTimeFormat(localeOf(language), { dateStyle: "medium" }).format(new Date(`${value}T00:00:00`)) : (tr ? "Hedef tarih yok" : localized("No target date"));

  const today = new Intl.DateTimeFormat("en-CA", { timeZone: "Europe/Istanbul" }).format(new Date());
  const money = (value: number) => formatCurrency(value, currency, language);
  const percentText = (value: number) => new Intl.NumberFormat(localeOf(language), { style: "percent" }).format(value / 100);
  const summary = summarizeGoals(goals, today);
  // The income plan is kept in TRY, so it is only compared with TRY goals.
  const comparePlan = planSavings > 0 && summary.monthly > 0 && currency === "TRY";
  const planEnough = planSavings >= summary.monthly;

  function deadlineBadge(goal: Goal) {
    const days = daysLeft(goal.deadline, today);
    if (days === null || days > 60 || goalRemaining(goal) === 0) return null;
    if (days < 0) return <span className="goal-badge late">{tr ? "Süresi geçti" : localized("Past the target date")}</span>;
    return <span className="goal-badge soon">{days === 0 ? (tr ? "Son gün" : localized("Last day")) : tr ? `${days} gün kaldı` : germanOr(days === 1 ? "Noch 1 Tag" : `Noch ${days} Tage`, days === 1 ? "1 day left" : `${days} days left`)}</span>;
  }

  function renderGoal(goal: Goal) {
    const current = Number(goal.current_amount); const target = Number(goal.target_amount);
    const percent = Math.min(100, Math.floor(current / target * 100));
    const complete = current >= target;
    const needed = monthlyNeeded(goal, today);
    const shared = familyGroups.filter((group) => (goal.sharedFamilyGroupIds ?? []).includes(group.id));
    return <article className={`panel goal-card ${complete ? "complete" : ""}`} key={goal.id}>
      <div className="goal-head">
        <span className="goal-icon">{complete ? <CheckCircle2 aria-hidden="true" /> : <Target aria-hidden="true" />}</span>
        <div><h3>{goal.name}</h3><p>{formatDate(goal.deadline)}</p></div>
        <DropdownMenu>
          <DropdownMenuTrigger asChild><Button variant="ghost" size="icon" aria-label={`${goal.name}: ${tr ? "diğer işlemler" : localized("more options")}`}><Ellipsis /></Button></DropdownMenuTrigger>
          <DropdownMenuContent align="end" className="max-w-72">
            <DropdownMenuItem onSelect={() => openEdit(goal)}><Pencil />{tr ? "Düzenle" : localized("Edit")}</DropdownMenuItem>
            {familyGroups.length > 0 && <>
              <DropdownMenuSeparator />
              <DropdownMenuLabel className="text-xs font-normal text-[var(--c-t-737c91)]">{tr ? "Yalnızca hedef adı ve ilerleme yüzdesi paylaşılır." : localized("Only the name and progress percentage are shared.")}</DropdownMenuLabel>
              {familyGroups.map((group) => <DropdownMenuItem key={group.id} onSelect={() => void toggleShare(goal, group.id)}><Users />{(goal.sharedFamilyGroupIds ?? []).includes(group.id) ? (tr ? `${group.name} · paylaşımı kapat` : germanOr(`${group.name} · Teilen beenden`, `${group.name} · stop sharing`)) : (tr ? `${group.name} ile paylaş` : germanOr(`Mit ${group.name} teilen`, `Share with ${group.name}`))}</DropdownMenuItem>)}
            </>}
            <DropdownMenuSeparator />
            <DropdownMenuItem variant="destructive" onSelect={() => setDeleteGoal(goal)}><Trash2 />{t("Delete")}</DropdownMenuItem>
          </DropdownMenuContent>
        </DropdownMenu>
      </div>
      <div className="goal-amount"><b>{money(current)}</b><span>/ {money(target)}</span></div>
      <Progress value={percent} aria-label={`${goal.name}: ${percentText(percent)}`} />
      <div className="goal-meta"><span>{complete ? (tr ? "Tamamlandı" : localized("Completed")) : `${percentText(percent)} ${t("complete")}`}</span>{!complete && <span>{money(goalRemaining(goal))} {t("to go")}</span>}</div>
      {needed !== null && <p className="goal-needed">{tr ? "Yetişmek için ayda yaklaşık" : localized("To make it, about this much a month:")} <b>{money(needed)}</b></p>}
      <div className="goal-tags">{deadlineBadge(goal)}{shared.length > 0 && <span className="goal-badge"><Users aria-hidden="true" />{shared.map((group) => group.name).join(", ")}</span>}</div>
      {!complete && <Button variant="secondary" onClick={() => { setProgressGoal(goal); setProgressAmount(""); }}><Plus />{tr ? "Para ekle" : localized("Add money")}</Button>}
    </article>;
  }

  return <>
    <PlansTabs active="goals" />
    <div className="page-head"><div><h2>{t("Your savings goals")}</h2><p>{tr ? "Birikim hedefi: bir şey için toplamak istediğin tutar." : localized("Savings goal: an amount you want to put aside for something.")}</p></div><Button onClick={openCreate}><Plus />{t("Create goal")}</Button></div>
    {error && <p className="form-error" role="alert">{error}</p>}
    {loading ? <div className="panel">{tr ? "Hedefler yükleniyor…" : localized("Loading goals…")}</div> : goals.length === 0 ? <div className="panel empty-accounts"><Target /><h3>{tr ? "Henüz hedef yok" : localized("No goals yet")}</h3><p>{tr ? "İlk hedefin için banka hesabı veya geçmiş işlem eklemen gerekmez." : localized("No bank account or past transactions are needed for your first goal.")}</p><Button onClick={openCreate}><Plus />{t("Create goal")}</Button></div> : <>
      <div className="goal-summary">
        <div className="panel"><span>{tr ? "Toplam biriken" : localized("Saved so far")}</span><strong>{money(summary.saved)}</strong></div>
        <div className="panel"><span>{tr ? "Toplam kalan" : localized("Still to save")}</span><strong>{money(summary.remaining)}</strong></div>
        <div className="panel"><span>{tr ? "Aylık gereken" : localized("Needed per month")}</span><strong>{summary.monthly > 0 ? money(summary.monthly) : "—"}</strong><small>{tr ? "Tarihi olan hedefler için" : localized("For goals with a target date")}</small></div>
      </div>
      {comparePlan && <p className={`goal-compare ${planEnough ? "enough" : "short"}`}>{planEnough
        ? (tr ? `Planın hedeflerine yetiyor: ayda ${money(planSavings)} ayırıyorsun, ${money(summary.monthly)} gerekiyor.` : germanOr(`Dein Plan reicht: Du legst monatlich ${money(planSavings)} zurück, nötig sind ${money(summary.monthly)}.`, `Your plan covers your goals: you set aside ${money(planSavings)} a month and need ${money(summary.monthly)}.`))
        : (tr ? `Planın ayda ${money(planSavings)}, hedeflerin ayda ${money(summary.monthly)} gerektiriyor. Tarihleri uzatabilir ya da payı artırabilirsin.` : germanOr(`Dein Plan spart monatlich ${money(planSavings)}, deine Ziele brauchen ${money(summary.monthly)}. Verschiebe die Termine oder erhöhe den Anteil.`, `Your plan saves ${money(planSavings)} a month; your goals need ${money(summary.monthly)}. You can move the dates or raise the share.`))}</p>}
      <div className="goal-grid">{sortGoals(goals).map(renderGoal)}</div>
    </>}
    <AllowancePlan onSavings={setPlanSavings} />

    <Dialog open={editorOpen} onOpenChange={setEditorOpen}><DialogContent><DialogHeader><DialogTitle>{editing ? (tr ? "Hedefi düzenle" : localized("Edit goal")) : t("Create goal")}</DialogTitle><DialogDescription>{tr ? "Hedef tutarını ve isteğe bağlı bitiş tarihini belirleyin." : localized("Set a target amount and an optional target date.")}</DialogDescription></DialogHeader><div className="goal-form"><label><span className="field-label">{tr ? "Ad" : localized("Name")}<RequiredMark /></span><Input value={draft.name} minLength={2} onChange={(event) => setDraft({ ...draft, name: event.target.value })} /></label><label><span className="field-label">{tr ? "Hedef tutar" : localized("Target amount")}<RequiredMark /></span><Input value={draft.targetAmount} type="number" min="1" step="0.01" onChange={(event) => setDraft({ ...draft, targetAmount: event.target.value })} /></label><label>{t("Target date")}<Input value={draft.deadline} type="date" onChange={(event) => setDraft({ ...draft, deadline: event.target.value })} /></label><Button disabled={saving || draft.name.trim().length < 2 || !draft.targetAmount} onClick={() => void saveGoal()}>{saving ? t("Saving…") : t("Save changes")}</Button></div></DialogContent></Dialog>
    <Dialog open={Boolean(progressGoal)} onOpenChange={(open) => { if (!open) setProgressGoal(null); }}><DialogContent><DialogHeader><DialogTitle>{tr ? "Para ekle" : localized("Add money")}</DialogTitle><DialogDescription>{progressGoal?.name}</DialogDescription></DialogHeader><div className="goal-form"><label><span className="field-label">{tr ? "Eklenecek tutar" : localized("Amount to add")}<RequiredMark /></span><Input autoFocus value={progressAmount} type="number" min="0.01" step="0.01" onChange={(event) => setProgressAmount(event.target.value)} /></label><Button disabled={saving || !progressAmount} onClick={() => void updateProgress()}><Plus />{tr ? "Ekle" : localized("Add")}</Button><Button variant="outline" disabled={saving} onClick={() => void updateProgress(true)}><CheckCircle2 />{tr ? "Tamamlandı olarak işaretle" : localized("Mark as completed")}</Button></div></DialogContent></Dialog>
    <AlertDialog open={Boolean(deleteGoal)} onOpenChange={(open) => { if (!open) setDeleteGoal(null); }}><AlertDialogContent><AlertDialogHeader><AlertDialogTitle>{tr ? "Bu hedef silinsin mi?" : localized("Delete this goal?")}</AlertDialogTitle><AlertDialogDescription>{tr ? "Hedef ve kayıtlı ilerleme kalıcı olarak silinir." : localized("The goal and its saved progress will be permanently removed.")}</AlertDialogDescription></AlertDialogHeader><AlertDialogFooter><AlertDialogCancel>{t("Cancel")}</AlertDialogCancel><AlertDialogAction onClick={() => void remove()}>{t("Delete")}</AlertDialogAction></AlertDialogFooter></AlertDialogContent></AlertDialog>
  </>;
}
