"use client";

import { useContext, useEffect, useState } from "react";
import { LanguageContext } from "@/components/providers/language-provider";
import Link from "next/link";
import { usePathname } from "next/navigation";
import { Users } from "lucide-react";
import { localized, fill } from "@/lib/i18n/localized";

type Invitation = { id: string; groupName: string };

/**
 * Points to pending family invitations from every page. A new account lands
 * on the dashboard after confirming its e-mail, so without this the
 * invitation would only show on the Family page.
 */
export function FamilyInviteBanner() {
  const pathname = usePathname();
  useContext(LanguageContext); // re-render when the language changes
  const [invitations, setInvitations] = useState<Invitation[]>([]);

  useEffect(() => {
    if (pathname === "/family") return;
    let active = true;
    fetch("/api/family/invitations", { cache: "no-store" })
      .then((response) => (response.ok ? response.json() : { invitations: [] }))
      .then((data: { invitations?: Invitation[] }) => { if (active) setInvitations(data.invitations ?? []); })
      .catch(() => {});
    return () => { active = false; };
  }, [pathname]);

  if (pathname === "/family" || invitations.length === 0) return null;
  const name = invitations[0].groupName;
  const text = invitations.length > 1
    ? (fill(localized("You have {invitationsCount} family group invitations."), { invitationsCount: invitations.length }))
    : (fill(localized("You were invited to the family group “{name}”."), { name }));
  return (
    <div className="family-invite-banner" role="status">
      <Users aria-hidden="true" />
      <span>{text}</span>
      <Link href="/family">{localized("View invitation")}</Link>
    </div>
  );
}
