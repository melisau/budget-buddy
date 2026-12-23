"use client";

import { useCallback, useContext, useEffect, useMemo, useState } from "react";

import { useFinanceDataVersion } from "@/lib/finance/data-events";

import { Check, Copy, Crown, MessageCircle, MoreHorizontal, Plus, Settings2, ReceiptText, ShieldCheck, Trash2, UserPlus, Users } from "lucide-react";

import { toast } from "@/lib/toast";

import { LanguageContext } from "@/components/providers/language-provider";

import { PanelHead } from "@/components/budgetbuddy/shared";

import { FamilyCollaboration } from "@/components/budgetbuddy/family-collaboration";

import { TransactionForm } from "@/components/transactions/transaction-form";

import { Button } from "@/components/ui/button";
import { useConfirm } from "@/components/ui/use-confirm";

import { Dialog, DialogContent, DialogDescription, DialogHeader, DialogTitle, DialogTrigger } from "@/components/ui/dialog";

import { DropdownMenu, DropdownMenuContent, DropdownMenuGroup, DropdownMenuItem, DropdownMenuTrigger } from "@/components/ui/dropdown-menu";

import { Badge } from "@/components/ui/badge";
import { ProfileAvatar } from "@/components/profile/profile-avatar";
import type { ProfileAvatarData } from "@/lib/profile/avatar";
import { AlertDialog, AlertDialogAction, AlertDialogCancel, AlertDialogContent, AlertDialogDescription, AlertDialogFooter, AlertDialogHeader, AlertDialogTitle } from "@/components/ui/alert-dialog";
import { Input } from "@/components/ui/input";

import { Progress } from "@/components/ui/progress";

import { Select, SelectContent, SelectGroup, SelectItem, SelectTrigger, SelectValue } from "@/components/ui/select";
import { RequiredMark } from "@/components/ui/required-mark";
import { FamilyUpcoming } from "@/components/budgetbuddy/family-upcoming";
import { AddIcon, Groups, PersonAdd, PersonOutline } from "@/components/brand/material-icons";
import { localized, localeOf, fill } from "@/lib/i18n/localized";

type FamilyMember = { avatar?: ProfileAvatarData | null; id: string; userId: string | null; name: string; email: string | null; role: "owner" | "member" | "viewer"; invitationStatus: "pending" | "accepted" | "declined" };

type FamilyGroup = { id: string; name: string; currency: string; ownerUserId: string; role: "owner" | "member" | "viewer"; members: FamilyMember[] };

type Invitation = { id: string; familyGroupId: string; groupName: string; role: "member" | "viewer" };

type Transaction = { id: string; title: string; amount: number; type: "income" | "expense"; familyGroupId: string | null; currency?: string; ownerUserId?: string | null; transactionDate: string; hasReceipt?: boolean };


function roleLabel(role: FamilyMember["role"]) { return role === "owner" ? (localized("Owner")) : role === "member" ? (localized("Member")) : (localized("Viewer")); }

export function FamilyScreen() {

  const [createOpen, setCreateOpen] = useState(false);

  const [manageOpen, setManageOpen] = useState(false);
  const { language } = useContext(LanguageContext);



  const [groups, setGroups] = useState<FamilyGroup[]>([]);

  const [invitations, setInvitations] = useState<Invitation[]>([]);

  const [transactions, setTransactions] = useState<Transaction[]>([]);

  const [selectedGroupId, setSelectedGroupId] = useState("");

  const [loading, setLoading] = useState(true);

  const reload = useCallback(async () => {

    setLoading(true);

    try {

      const [familyResult, inviteResult, transactionResult] = await Promise.all([fetch("/api/family"), fetch("/api/family/invitations"), fetch("/api/transactions")]);

      const [family, invite, transaction] = await Promise.all([familyResult.json(), inviteResult.json(), transactionResult.json()]) as [{ groups?: FamilyGroup[]; error?: string }, { invitations?: Invitation[] }, { transactions?: Transaction[] }];

      if (!familyResult.ok) throw new Error(family.error);

      setGroups(family.groups ?? []); setInvitations(invite.invitations ?? []); setTransactions(transaction.transactions ?? []);

      setSelectedGroupId((current) => current && (family.groups ?? []).some((group) => group.id === current) ? current : family.groups?.[0]?.id ?? "");

    } catch (error) {

      toast.error(error instanceof Error && error.message ? error.message : (localized("Unable to load family data.")));

    } finally { setLoading(false); }

  }, []);

  const dataVersion = useFinanceDataVersion();

  useEffect(() => { const timer = window.setTimeout(() => void reload(), 0); return () => window.clearTimeout(timer); }, [dataVersion, reload]);

  const group = groups.find((item) => item.id === selectedGroupId) ?? null;

  const familyTransactions = useMemo(() => transactions.filter((item) => item.familyGroupId === group?.id), [transactions, group?.id]);
  // Totals are in the group's currency; other currencies are listed but never added up.
  const countedTransactions = familyTransactions.filter((item) => (item.currency ?? group?.currency) === group?.currency);
  const otherCurrencies = familyTransactions.length - countedTransactions.length;

  const income = countedTransactions.filter((item) => item.type === "income").reduce((sum, item) => sum + item.amount, 0);

  const expenses = countedTransactions.filter((item) => item.type === "expense").reduce((sum, item) => sum + item.amount, 0);

  const money = (value: number, currency?: string) => new Intl.NumberFormat(localized("en-US"), { style: "currency", currency: currency ?? group?.currency ?? "TRY", maximumFractionDigits: 2 }).format(value);

  const respond = async (invitation: Invitation, accept: boolean) => {

    const response = await fetch(`/api/family/invitations/${invitation.id}/respond`, { method: "POST", headers: { "Content-Type": "application/json" }, body: JSON.stringify({ accept }) });

    const payload = await response.json().catch(() => ({})) as { error?: string };

    if (!response.ok) { toast.error(payload.error ?? (localized("Unable to update invitation."))); return; }

    toast.success(accept ? (localized("Family invitation accepted.")) : (localized("Invitation declined.")));

    void reload();

  };

  if (loading && !groups.length) return null;

  if (!group) return <EmptyFamily invitations={invitations} onRespond={respond} onCreated={reload} />;

  const writable = group.role !== "viewer";

  const accepted = group.members.filter((member) => member.invitationStatus === "accepted");

  const spendTotal = Math.max(expenses, 1);

  const shownMembers = group.members.filter((member) => member.invitationStatus !== "declined");

  return <section className="family-page">

    {/* Phones: the group as one card, as in the mobile app; the page heading and members panel below are for wider screens. */}
    <article className="panel family-group-card">
      <header><span aria-hidden="true"><Groups /></span><div>{groups.length > 1 ? <Select value={group.id} onValueChange={setSelectedGroupId}><SelectTrigger className="family-title-select" aria-label={localized("Select family group")}><SelectValue /></SelectTrigger><SelectContent><SelectGroup>{groups.map((item) => <SelectItem key={item.id} value={item.id}>{item.name}</SelectItem>)}</SelectGroup></SelectContent></Select> : <h2>{group.name}</h2>}<small>{shownMembers.length} {localized("members")}</small></div></header>
      {shownMembers.map((member) => <MemberRow key={member.id} group={group} member={member} onComplete={reload} compact />)}
      <div className="family-group-actions">
        {group.role === "owner" && <InviteMember group={group} onComplete={reload} text />}
        <Button variant="ghost" className="family-text-action" onClick={() => setManageOpen(true)}><Settings2 />{localized("Manage group")}</Button>
      </div>
    </article>
    {writable && <FamilyTransaction group={group} onComplete={reload} fab />}

    <header className="family-page-heading"><div><span className="family-eyebrow">{localized("FAMILY SPACE")}</span>{groups.length > 1 ? <Select value={group.id} onValueChange={setSelectedGroupId}><SelectTrigger className="family-title-select" aria-label={localized("Select family group")}><SelectValue /></SelectTrigger><SelectContent><SelectGroup>{groups.map((item) => <SelectItem key={item.id} value={item.id}>{item.name}</SelectItem>)}</SelectGroup></SelectContent></Select> : <h2>{group.name}</h2>}<p>{localized("Your shared budget and daily needs, in one place.")}</p></div><div className="family-page-actions">

      {group.role === "owner" && <InviteMember group={group} onComplete={reload} />}

      {writable && <FamilyTransaction group={group} onComplete={reload} />}

      <DropdownMenu><DropdownMenuTrigger asChild><Button variant="outline" size="icon" aria-label={localized("Group options")}><MoreHorizontal /></Button></DropdownMenuTrigger><DropdownMenuContent align="end"><DropdownMenuGroup><DropdownMenuItem onSelect={() => setCreateOpen(true)}><Plus />{localized("Create group")}</DropdownMenuItem><DropdownMenuItem onSelect={() => setManageOpen(true)}><Settings2 />{localized("Manage group")}</DropdownMenuItem></DropdownMenuGroup></DropdownMenuContent></DropdownMenu>

    </div></header>

    <CreateFamily onComplete={reload} open={createOpen} onOpenChange={setCreateOpen} />

    <GroupControls group={group} onComplete={reload} open={manageOpen} onOpenChange={setManageOpen} onCreate={() => { setManageOpen(false); setCreateOpen(true); }} />

    {invitations.length > 0 && <div className="panel family-invites"><b>{localized("Pending family invitations")}</b>{invitations.map((invite) => <div key={invite.id}><span>{invite.groupName} · {roleLabel(invite.role)}</span><Button size="sm" onClick={() => void respond(invite, true)}>{localized("Accept")}</Button><Button size="sm" variant="outline" onClick={() => void respond(invite, false)}>{localized("Decline")}</Button></div>)}</div>}

    <div className="family-banner"><div><span><Users /></span><div><small>{localized("TOTAL FAMILY BALANCE")}</small><strong>{money(income - expenses)}</strong><p>{accepted.length} {localized("members")}</p>{otherCurrencies > 0 && <p>{fill(localized("{otherCurrencies} in another currency, not counted"), { otherCurrencies })}</p>}</div></div><div><b>{money(income)}<small>{localized("Total income")}</small></b><b>{money(expenses)}<small>{localized("Total expenses")}</small></b><b>{income ? new Intl.NumberFormat(localeOf(language), { style: "percent", maximumFractionDigits: 0 }).format(Math.max(0, (income - expenses) / income)) : "—"}<small>{localized("Savings rate")}</small></b></div></div>

    <FamilyCollaboration key={group.id} groupId={group.id} role={group.role} members={group.members} />

    <div className="family-grid">

      <FamilyUpcoming groupId={group.id} currency={group.currency} members={group.members} />
      <article className="panel family-members"><PanelHead title={localized("Family members")} sub={localized("Roles and access")} />{group.members.filter((member) => member.invitationStatus !== "declined").map((member) => <MemberRow key={member.id} group={group} member={member} onComplete={reload} />)}</article>

      <article className="panel family-spending"><PanelHead title={localized("Family transactions")} sub={localized("Expenses by transaction owner")} />{accepted.map((member) => { const spent = member.userId ? countedTransactions.filter((item) => item.type === "expense" && item.ownerUserId === member.userId).reduce((sum, item) => sum + item.amount, 0) : 0; const percent = Math.round(spent / spendTotal * 100); return <div className="member-spend" key={member.id}><div><b>{member.name}</b><span>{money(spent)}</span></div><Progress value={percent} /><small>{percent}%</small></div>; })}</article>

      <article className="panel family-activity"><PanelHead title={localized("Family activity")} sub={localized("Recent shared transactions")} />{familyTransactions.length ? familyTransactions.slice(0, 6).map((transaction) => <div className="family-tx" key={transaction.id}><span>{transaction.title.slice(0, 1).toUpperCase()}</span><div><b>{transaction.title}</b><small>{transaction.transactionDate}</small></div>{transaction.hasReceipt && <FamilyReceiptLink transactionId={transaction.id} />}<strong className={transaction.type === "income" ? "pos" : "neg"}>{transaction.type === "income" ? "+" : "−"}{money(transaction.amount, transaction.currency)}</strong></div>) : <p className="empty-copy">{localized("There are no shared transactions yet.")}</p>}</article>

      <article className="panel family-rules"><PanelHead title={localized("Group permissions")} sub={localized("Safe shared access")} /><ul><li><Check /><span><b>{localized("Owner")}</b>{localized(" manages invitations and roles.")}</span></li><li><Check /><span><b>{localized("Member")}</b>{localized(" adds family transactions.")}</span></li><li><Check /><span><b>{localized("Viewer")}</b>{localized(" sees data but cannot change it.")}</span></li></ul><p><ShieldCheck />{localized("Transaction records keep the creator and owner.")}</p></article>

    </div>

  </section>;

}

function FamilyReceiptLink({ transactionId }: { transactionId: string }) {

  const [opening, setOpening] = useState(false);

  const open = async () => { setOpening(true); try { const response = await fetch(`/api/transactions/${transactionId}/receipt`, { cache: "no-store" }); const payload = await response.json() as { url?: string; error?: string }; if (!response.ok || !payload.url) throw new Error(payload.error); window.open(payload.url, "_blank", "noopener,noreferrer"); } catch (error) { toast.error(error instanceof Error && error.message ? error.message : (localized("Unable to open receipt."))); } finally { setOpening(false); } };

  return <Button variant="ghost" size="sm" className="family-receipt" disabled={opening} onClick={() => void open()}><ReceiptText />{localized("Receipt")}</Button>;

}

function EmptyFamily({ invitations, onRespond, onCreated }: { invitations: Invitation[]; onRespond: (invite: Invitation, accept: boolean) => Promise<void>; onCreated: () => Promise<void> }) { return <section className="family-page"><div className="panel empty-family"><Users /><h2>{localized("Create a family group")}</h2><p>{localized("Start a shared budget, then invite members with their email addresses.")}</p><CreateFamily onComplete={onCreated} />{invitations.length > 0 && <div className="family-invites">{invitations.map((invite) => <div key={invite.id}><span>{invite.groupName} · {roleLabel(invite.role)}</span><Button size="sm" onClick={() => void onRespond(invite, true)}>{localized("Accept")}</Button><Button size="sm" variant="outline" onClick={() => void onRespond(invite, false)}>{localized("Decline")}</Button></div>)}</div>}</div></section>; }

function CreateFamily({ onComplete, open: controlledOpen, onOpenChange }: { onComplete: () => Promise<void>; open?: boolean; onOpenChange?: (open: boolean) => void }) { const tr = useContext(LanguageContext).language === "tr"; const [name, setName] = useState(""); const [localOpen, setLocalOpen] = useState(false); const open = controlledOpen ?? localOpen; const setOpen = onOpenChange ?? setLocalOpen; const [saving, setSaving] = useState(false); const submit = async (event: React.FormEvent) => { event.preventDefault(); setSaving(true); try { const response = await fetch("/api/family", { method: "POST", headers: { "Content-Type": "application/json" }, body: JSON.stringify({ name }) }); const payload = await response.json() as { error?: string }; if (!response.ok) throw new Error(payload.error); toast.success(localized("Family group created.")); setOpen(false); setName(""); await onComplete(); } catch (error) { toast.error(error instanceof Error && error.message ? error.message : "Unable to create family group."); } finally { setSaving(false); } }; return <Dialog open={open} onOpenChange={setOpen}>{!onOpenChange && <DialogTrigger asChild><Button><Plus />{localized("Create group")}</Button></DialogTrigger>}<DialogContent><DialogHeader><DialogTitle>{localized("New family group")}</DialogTitle><DialogDescription>{localized("You will be the first owner of this group.")}</DialogDescription></DialogHeader><form className="modal" onSubmit={submit}><label><span className="field-label">{localized("Group name")}<RequiredMark /></span><Input value={name} onChange={(event) => setName(event.target.value)} placeholder={localized("e.g. Uyar Family")} /></label><Button disabled={saving} type="submit">{saving ? (localized("Creating…")) : (tr ? "Grubu oluştur" : localized("Create group"))}</Button></form></DialogContent></Dialog>; }

function InviteMember({ group, onComplete, text = false }: { group: FamilyGroup; onComplete: () => Promise<void>; text?: boolean }) {

  const [open, setOpen] = useState(false);

  const [email, setEmail] = useState("");

  const [role, setRole] = useState<"member" | "viewer">("member");

  const [saving, setSaving] = useState(false);

  const [invitationUrl, setInvitationUrl] = useState("");

  const changeOpen = (next: boolean) => {

    setOpen(next);

    if (!next) { setEmail(""); setRole("member"); setInvitationUrl(""); }

  };

  const submit = async (event: React.FormEvent) => {

    event.preventDefault(); setSaving(true);

    try {

      const response = await fetch("/api/family/invitations", { method: "POST", headers: { "Content-Type": "application/json" }, body: JSON.stringify({ familyGroupId: group.id, email, role }) });

      const payload = await response.json() as { error?: string; invitationUrl?: string };

      if (!response.ok || !payload.invitationUrl) throw new Error(payload.error);

      setInvitationUrl(payload.invitationUrl);

      toast.success(localized("Invitation ready. Share the link with your family member."));

      await onComplete();

    } catch (error) { toast.error(error instanceof Error && error.message ? error.message : "Unable to create invitation."); }

    finally { setSaving(false); }

  };

  const copyLink = async () => {

    try { await navigator.clipboard.writeText(invitationUrl); toast.success(localized("Invitation link copied.")); }

    catch { toast.error(localized("Unable to copy the link.")); }

  };

  const shareOnWhatsApp = () => {

    const message = fill(localized("You are invited to the {name} Budget Buddy family group. Open the link and sign in with {email}: {invitationUrl}"), { name: group.name, email, invitationUrl });

    window.open(`https://wa.me/?text=${encodeURIComponent(message)}`, "_blank", "noopener,noreferrer");

  };

  return <Dialog open={open} onOpenChange={changeOpen}><DialogTrigger asChild><Button variant={text ? "ghost" : "outline"} className={text ? "family-text-action" : undefined}>{text ? <PersonAdd /> : <UserPlus />}{localized("Invite member")}</Button></DialogTrigger><DialogContent><DialogHeader><DialogTitle>{localized("Invite a family member")}</DialogTitle><DialogDescription>{invitationUrl ? (localized("Invitation saved. Share the link only with the invited person.")) : (localized("The email address verifies the invitation; no email is sent."))}</DialogDescription></DialogHeader>{invitationUrl ? <div className="modal"><Input readOnly value={invitationUrl} aria-label={localized("Invitation link")} /><Button type="button" onClick={() => void copyLink()}><Copy />{localized("Copy invitation link")}</Button><Button type="button" variant="outline" onClick={shareOnWhatsApp}><MessageCircle />{localized("Share on WhatsApp")}</Button><Button type="button" variant="ghost" onClick={() => changeOpen(false)}>{localized("Done")}</Button></div> : <form className="modal" onSubmit={submit}><label><span className="field-label">{localized("Email address")}<RequiredMark /></span><Input required type="email" value={email} onChange={(event) => setEmail(event.target.value)} placeholder="family@example.com" /></label><label><span className="field-label">{localized("Role")}<RequiredMark /></span><Select value={role} onValueChange={(value) => setRole(value as "member" | "viewer")}><SelectTrigger><SelectValue /></SelectTrigger><SelectContent><SelectItem value="member">{localized("Member")}</SelectItem><SelectItem value="viewer">{localized("Viewer")}</SelectItem></SelectContent></Select></label><Button disabled={saving} type="submit">{saving ? (localized("Preparing…")) : (localized("Create invitation link"))}</Button></form>}</DialogContent></Dialog>;

}

function FamilyTransaction({ group, onComplete, fab = false }: { group: FamilyGroup; onComplete: () => Promise<void>; fab?: boolean }) { const [open, setOpen] = useState(false); return <Dialog open={open} onOpenChange={setOpen}><DialogTrigger asChild><Button className={fab ? "page-fab mobile-fab-only" : undefined}>{fab ? <AddIcon /> : <Plus />}{localized("Add family transaction")}</Button></DialogTrigger><DialogContent><DialogHeader><DialogTitle>{localized("Add family transaction")}</DialogTitle><DialogDescription>{localized("This transaction is saved only in your name; other members can view it.")}</DialogDescription></DialogHeader><TransactionForm familyGroupId={group.id} onSuccess={() => { setOpen(false); void onComplete(); }} /></DialogContent></Dialog>; }

function GroupControls({ group, onComplete, open: controlledOpen, onOpenChange, onCreate }: { group: FamilyGroup; onComplete: () => Promise<void>; open?: boolean; onOpenChange?: (open: boolean) => void; onCreate?: () => void }) { const [confirm, confirmDialog] = useConfirm(); const [localOpen, setLocalOpen] = useState(false); const open = controlledOpen ?? localOpen; const setOpen = onOpenChange ?? setLocalOpen; const [nextOwner, setNextOwner] = useState(""); const [saving, setSaving] = useState(false); const people = group.members.filter((member) => member.invitationStatus === "accepted" && member.userId && member.role !== "owner"); const request = async (url: string, method: string, body?: object) => { setSaving(true); try { const response = await fetch(url, { method, headers: body ? { "Content-Type": "application/json" } : undefined, body: body ? JSON.stringify(body) : undefined }); const payload = await response.json().catch(() => ({})) as { error?: string }; if (!response.ok) throw new Error(payload.error); setOpen(false); await onComplete(); } catch (error) { toast.error(error instanceof Error && error.message ? error.message : "Unable to update family group."); } finally { setSaving(false); } }; const transfer = () => { if (nextOwner) void request(`/api/family/${group.id}`, "PATCH", { transferOwnershipTo: nextOwner }); }; const leave = async () => { if (await confirm(localized("Leave this family group?"), localized("Leave family group"))) void request(`/api/family/${group.id}/leave`, "POST"); }; const remove = async () => { if (await confirm(localized("Delete this family group, its shopping list and wishlists? Shared transactions stay as personal transactions of whoever added them."), localized("Delete family group"))) void request(`/api/family/${group.id}`, "DELETE"); }; return <Dialog open={open} onOpenChange={setOpen}>{!onOpenChange && <DialogTrigger asChild><Button variant="outline">{localized("Manage group")}</Button></DialogTrigger>}<DialogContent><DialogHeader><DialogTitle>{localized("Manage family group")}</DialogTitle><DialogDescription>{group.role === "owner" ? (localized("You can transfer ownership or delete the group.")) : (localized("You can leave this group."))}</DialogDescription></DialogHeader>{group.role === "owner" ? <div className="modal"><label><span className="field-label">{localized("New owner")}<RequiredMark /></span><Select value={nextOwner} onValueChange={setNextOwner}><SelectTrigger><SelectValue placeholder={localized("Choose a member")} /></SelectTrigger><SelectContent>{people.map((member) => <SelectItem key={member.id} value={member.userId!}>{member.name}</SelectItem>)}</SelectContent></Select></label><Button disabled={!nextOwner || saving} type="button" variant="outline" onClick={transfer}>{localized("Transfer ownership")}</Button><Button disabled={saving} type="button" variant="destructive" onClick={() => void remove()}>{localized("Delete family group")}</Button></div> : <div className="modal"><Button disabled={saving} type="button" variant="destructive" onClick={() => void leave()}>{localized("Leave family group")}</Button></div>}{onCreate && <Button className="family-create-action" type="button" variant="outline" onClick={onCreate}><Plus />{localized("Create group")}</Button>}{confirmDialog}</DialogContent></Dialog>; }

function MemberRow({ group, member, onComplete, compact = false }: { group: FamilyGroup; member: FamilyMember; onComplete: () => Promise<void>; compact?: boolean }) {
  const canManage = group.role === "owner" && member.role !== "owner";
  const [removing, setRemoving] = useState(false);
  const [busy, setBusy] = useState(false);
  async function update(method: "PATCH" | "DELETE", role?: "member" | "viewer") {
    setBusy(true);
    try {
      const response = await fetch(`/api/family/${group.id}/members/${member.id}`, { method, headers: { "Content-Type": "application/json" }, body: role ? JSON.stringify({ role }) : undefined });
      if (!response.ok) throw new Error();
      toast.success(method === "DELETE" ? (localized("Member removed.")) : (localized("Role updated.")));
      await onComplete();
    } catch { toast.error(localized("Unable to update member. Please retry.")); }
    finally { setBusy(false); }
  }
  const memberMenu = <DropdownMenu><DropdownMenuTrigger asChild><Button variant="ghost" size="icon" disabled={busy} aria-label={`${member.name}: ${localized("Member options")}`}><MoreHorizontal /></Button></DropdownMenuTrigger><DropdownMenuContent align="end"><DropdownMenuGroup><DropdownMenuItem disabled={member.role === "member"} onSelect={() => void update("PATCH", "member")}><Users />{localized("Make member")}</DropdownMenuItem><DropdownMenuItem disabled={member.role === "viewer"} onSelect={() => void update("PATCH", "viewer")}><ShieldCheck />{localized("Make viewer")}</DropdownMenuItem><DropdownMenuItem variant="destructive" onSelect={() => setRemoving(true)}><Trash2 />{localized("Remove member")}</DropdownMenuItem></DropdownMenuGroup></DropdownMenuContent></DropdownMenu>;
  const removeDialog = <AlertDialog open={removing} onOpenChange={setRemoving}><AlertDialogContent><AlertDialogHeader><AlertDialogTitle>{localized("Remove this member?")}</AlertDialogTitle><AlertDialogDescription>{localized("Their access to this family group will be removed. You can invite them again later.")}</AlertDialogDescription></AlertDialogHeader><AlertDialogFooter><AlertDialogCancel>{localized("Cancel")}</AlertDialogCancel><AlertDialogAction variant="destructive" disabled={busy} onClick={() => void update("DELETE")}>{localized("Remove")}</AlertDialogAction></AlertDialogFooter></AlertDialogContent></AlertDialog>;
  // Compact: the mobile app's member line, an icon with the name and "Role · invitation pending".
  if (compact) return <div className="family-member-line"><PersonOutline /><div><b>{member.name}</b><small>{roleLabel(member.role)}{member.invitationStatus === "pending" && ` · ${localized("invitation pending")}`}</small></div>{canManage && <>{memberMenu}{removeDialog}</>}</div>;
  return <div className="family-member-row"><ProfileAvatar name={member.name} avatar={member.avatar} /><div className="family-member-identity"><b>{member.name}</b><div className="family-member-labels"><Badge variant="secondary" className="family-role-badge" data-role={member.role}>{member.role === "owner" && <Crown aria-hidden="true" />}{roleLabel(member.role)}</Badge>{member.invitationStatus === "pending" && <span className="family-invite-status">{localized("Invitation pending")}</span>}</div></div>
    {canManage && <>{memberMenu}{removeDialog}</>}
  </div>;
}
