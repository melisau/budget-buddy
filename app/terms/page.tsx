"use client";
import { useContext } from "react";

import Link from "next/link";
import { LanguageContext, LanguageSelect } from "@/components/providers/language-provider";
import { LEGAL_CONTACT_EMAIL, LEGAL_CONTROLLER_NAME } from "@/lib/legal";
import { localized, fill } from "@/lib/i18n/localized";

export default function TermsPage() {
  useContext(LanguageContext); // re-render when the language changes
  return <main className="legal" id="main-content" tabIndex={-1}>
    <header><Link href="/">BudgetBuddy</Link><LanguageSelect /></header>
    <h1>{localized("Terms of Use")}</h1>
    <p>{localized("Budget Buddy helps organize personal finance records. It does not provide investment, credit, or legal advice.")}</p>
    <h2>{localized("Use")}</h2>
    <p>{localized("You are responsible for account security and the accuracy of the data you enter. Transactions shared with a family group can be viewed by accepted group members.")}</p>
    <h2>{localized("Service")}</h2>
    <p>{localized("Features and free usage quotas may change over time. Pricing and scope are shown before a paid plan is activated.")}</p>
    <h2>{localized("Account termination")}</h2>
    <p>{localized("You may delete your account from Settings. Abuse or activity that threatens service security may result in restricted access.")}</p>
    <h2>{localized("AI assistant")}</h2>
    <p>{localized("AI assistant answers are an automated summary of your records and may contain mistakes. Check your own records before making financial decisions.")}</p>
    <h2>{localized("Contact")}</h2>
    <p>{fill(localized("Budget Buddy is operated by {LEGAL_CONTROLLER_NAME}. Questions: {LEGAL_CONTACT_EMAIL}. How personal data is processed is described in the "), { LEGAL_CONTROLLER_NAME, LEGAL_CONTACT_EMAIL })}<Link href="/privacy">{localized("Privacy Policy and KVKK Notice")}</Link>{localized(".")}</p>
  </main>;
}
