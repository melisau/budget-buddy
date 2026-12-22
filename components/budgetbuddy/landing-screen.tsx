"use client";

import { useContext, useEffect, useState, type CSSProperties } from "react";
import {
  Area,
  AreaChart,
  ResponsiveContainer,
} from "recharts";
import {
  ArrowDownRight,
  ArrowRight,
  ArrowUpRight,
  Bot,
  ChartNoAxesCombined,
  Check,
  FileSpreadsheet,
  Landmark,
  Menu,
  PiggyBank,
  Play,
  ShieldCheck,
  Sparkles,
  Target,
  X,
  type LucideIcon,
} from "lucide-react";
import Link from "next/link";
import { localeOf } from "@/lib/i18n/localized";
import { Logo } from "@/components/layout/logo";
import { useAuthUser } from "@/components/providers/auth-provider";
import { LanguageContext, LanguageSelect, useT } from "@/components/providers/language-provider";
import { Accordion, AccordionContent, AccordionItem, AccordionTrigger } from "@/components/ui/accordion";
import { Button } from "@/components/ui/button";
import type { Navigate } from "@/components/budgetbuddy/view-types";
import { BILLING_ENABLED } from "@/lib/billing/launch";
import { LANDING_FAQ } from "@/lib/seo/landing-faq";

const flow = [
  { m: "Apr", income: 43, expense: 29 },
  { m: "May", income: 46, expense: 31 },
  { m: "Jun", income: 45, expense: 30 },
  { m: "Jul", income: 49, expense: 32 },
  { m: "Aug", income: 51, expense: 34 },
  { m: "Sep", income: 55, expense: 30.7 },
];

const compactSection: CSSProperties = {
  paddingInline: "20px",
  width: "100%",
  maxWidth: "100%",
};
const compactGrid: CSSProperties = {
  display: "grid",
  gridTemplateColumns: "minmax(0, 1fr)",
  width: "100%",
};
const compactCard: CSSProperties = {
  gridColumn: "auto",
  gridRow: "auto",
  width: "100%",
  minWidth: 0,
};

// The hero's sample month; savings and the percentage are worked out from these.
const EXAMPLE_INCOME = 55_000;
const EXAMPLE_EXPENSES = 30_700;

const featureCards = [
  [FileSpreadsheet, "Review-first CSV import", "Add manually or approve imported rows."],
  [Landmark, "All accounts, one view", "Cash, checking, savings, cards and wallets."],
  [Target, "Goals that feel reachable", "Turn big plans into visible milestones."],
] as const satisfies ReadonlyArray<readonly [LucideIcon, string, string]>;

const howSteps = [
  ["01", "Add your money", "Enter transactions manually or import a CSV."],
  ["02", "Set your plan", "Create budgets and savings goals that fit your life."],
  ["03", "See what matters", "Use your dashboard and focused AI insights."],
] as const;

const faqs = LANDING_FAQ.map((item) => item.en);

export function LandingScreen({ go }: { go: Navigate }) {
  const [menu, setMenu] = useState(false);
  const [compact, setCompact] = useState(false);
  const [scrolled, setScrolled] = useState(false);
  const t = useT();
  const { language } = useContext(LanguageContext);
  // Known only in the browser: the server HTML, which search engines index, always says "Sign in".
  const { user } = useAuthUser();
  const account = user ? { href: "/dashboard", label: t("Go to dashboard") } : { href: "/sign-in", label: t("Sign in") };
  const money = (value: number) => new Intl.NumberFormat(localeOf(language), { style: "currency", currency: "TRY", currencyDisplay: "narrowSymbol", maximumFractionDigits: 0 }).format(value);
  const savedPercent = new Intl.NumberFormat(localeOf(language), { style: "percent", maximumFractionDigits: 1 }).format((EXAMPLE_INCOME - EXAMPLE_EXPENSES) / EXAMPLE_INCOME);

  useEffect(() => {
    const media = window.matchMedia("(max-width: 900px)");
    const sync = () => setCompact(media.matches);
    sync();
    media.addEventListener("change", sync);
    return () => media.removeEventListener("change", sync);
  }, []);

  useEffect(() => {
    const sync = () => setScrolled(window.scrollY > 8);
    sync();
    window.addEventListener("scroll", sync, { passive: true });
    return () => window.removeEventListener("scroll", sync);
  }, []);

  const closeMenu = () => setMenu(false);

  return (
    <div className="landing" data-compact={compact ? "true" : undefined}>
      <header className={scrolled ? "land-bar scrolled" : "land-bar"}>
        <div className="land-nav">
          <Logo mark={false} go={() => window.scrollTo({ top: 0 })} />
          <nav id="landing-menu" aria-label={t("Main menu")} className={menu ? "open" : ""}>
            <a href="#features" onClick={closeMenu}>{t("Features")}</a>
            <a href="#how" onClick={closeMenu}>{t("How it works")}</a>
            <a href="#pricing" onClick={closeMenu}>{t("Pricing")}</a>
            <a href="#faq" onClick={closeMenu}>{t("FAQ")}</a>
            <div className="land-menu-actions">
              <Button variant="outline" asChild><Link href={account.href} onClick={closeMenu}>{account.label}</Link></Button>
              <Button asChild><Link href="/sign-up" onClick={closeMenu}>{t("Start for free")}</Link></Button>
            </div>
          </nav>
          <div className="land-actions">
            <Link href={account.href} className="land-sign-in"><span data-text={account.label}>{account.label}</span></Link>
          </div>
          <button
            type="button"
            className="hamb"
            aria-label={menu ? t("Close menu") : t("Open menu")}
            aria-expanded={menu}
            aria-controls="landing-menu"
            onClick={() => setMenu((current) => !current)}
          >
            {menu ? <X /> : <Menu />}
          </button>
        </div>
      </header>

      <main id="main-content" tabIndex={-1}>
        <section className="hero">
          <div>
            <span className="eyebrow"><Sparkles /> {t("Know where your money goes. Plan where it should go.")}</span>
            <h1>{t("Take control of your money without complicated spreadsheets.")}</h1>
            <p>{t("Track income, expenses and budgets in one place, then let BudgetBuddy turn your financial data into simple, useful insights.")}</p>
            <div className="hero-btns">
              <Button size="lg" asChild><Link href="/sign-up">{t("Start for free")} <ArrowRight /></Link></Button>
              <Button size="lg" variant="outline" onClick={() => go("dashboard")}><Play /> {t("See how it works")}</Button>
            </div>
            <div className="trust">
              <span><Check />{t("No credit card")}</span>
              <span><Check />{t("Setup in 2 minutes")}</span>
              <span><ShieldCheck />{t("Private by design")}</span>
            </div>
          </div>
          <div className="hero-ui">
            <div className="balance"><span>{t("Total balance")}<small>{t("All accounts")}</small></span><strong>{money(82_600)}</strong></div>
            <div className="hero-chart">
              <ResponsiveContainer minWidth={0} initialDimension={{ width: 320, height: 220 }}>
                <AreaChart data={flow}>
                  <defs><linearGradient id="landing-balance-gradient"><stop stopColor="#4258d5" stopOpacity=".3" /><stop offset="1" stopColor="#4258d5" stopOpacity="0" /></linearGradient></defs>
                  <Area dataKey="income" stroke="#4258d5" strokeWidth={3} fill="url(#landing-balance-gradient)" isAnimationActive={false} />
                </AreaChart>
              </ResponsiveContainer>
            </div>
            <div className="mini-stats">
              <span><i className="green"><ArrowUpRight /></i>{t("Income")}<b>{money(EXAMPLE_INCOME)}</b></span>
              <span><i className="coral"><ArrowDownRight /></i>{t("Expenses")}<b>{money(EXAMPLE_EXPENSES)}</b></span>
              <span><i><PiggyBank /></i>{t("Saved")}<b>{savedPercent}</b></span>
            </div>
            <div className="float-tip"><Sparkles /><span><b>{t("You are on track")}</b><small>{t("You saved {amount} this month.").replace("{amount}", money(EXAMPLE_INCOME - EXAMPLE_EXPENSES))}</small></span></div>
          </div>
        </section>

        <section id="features" className="section" style={compact ? compactSection : undefined}>
          <header><span className="eyebrow">{t("Everything in one calm place")}</span><h2>{t("Your finances, finally easy to understand.")}</h2><p>{t("Everyday transactions become a clear plan you can act on.")}</p></header>
          <div className="features" style={compact ? compactGrid : undefined}>
            <article className="wide" style={compact ? compactCard : undefined}>
              <ChartNoAxesCombined /><h3>{t("See where your money goes")}</h3><p>{t("Simple cash-flow and category views reveal the patterns that matter.")}</p>
              <div className="bars">{[52, 72, 59, 88, 68, 94].map((height) => <i key={height} style={{ height: `${height}%` }} />)}</div>
            </article>
            <article className="ai-card" style={compact ? compactCard : undefined}>
              <Bot /><h3>{t("Ask in plain language")}</h3><p>{t("Get explanations grounded in your spending—not generic financial advice.")}</p>
              <div>{t("Where am I overspending?")}<span><Sparkles />{t("Dining is 24% higher than last month.")}</span></div>
            </article>
            {featureCards.map(([Icon, heading, copy]) => <article key={heading} style={compact ? compactCard : undefined}><Icon /><h3>{t(heading)}</h3><p>{t(copy)}</p></article>)}
          </div>
        </section>

        <section id="how" className="section how" style={compact ? compactSection : undefined}>
          <header><span className="eyebrow">{t("How it works")}</span><h2>{t("From scattered numbers to a clear next step.")}</h2></header>
          <div style={compact ? compactGrid : undefined}>
            {howSteps.map(([number, heading, copy]) => <article key={number} style={compact ? compactCard : undefined}><b>{number}</b><h3>{t(heading)}</h3><p>{t(copy)}</p></article>)}
          </div>
        </section>

        <Pricing />

        <section id="faq" className="section faq">
          <div><span className="eyebrow">{t("Questions, answered")}</span><h2>{t("Know before you start.")}</h2><p>{t("BudgetBuddy helps you understand your own data. It does not provide investment advice.")}</p></div>
          <Accordion type="single" collapsible>
            {faqs.map(([question, answer]) => <AccordionItem value={question} key={question}><AccordionTrigger>{t(question)}</AccordionTrigger><AccordionContent forceMount>{t(answer)}</AccordionContent></AccordionItem>)}
          </Accordion>
        </section>

        <section className="cta">
          <div><span className="eyebrow">{t("A calmer money routine starts here")}</span><h2>{t("Make your money make sense.")}</h2></div>
          <Button size="lg" variant="secondary" asChild><Link href="/sign-up">{t("Start for free")} <ArrowRight /></Link></Button>
        </section>
      </main>

      <footer id="about"><div className="footer-brand"><Logo mark={false} /><p>{t("Personal finance clarity, without the clutter.")}</p></div><div className="footer-meta"><span><Link href="/privacy">{t("Privacy")}</Link> · <Link href="/terms">{t("Terms")}</Link></span><LanguageSelect /></div><small>{`© ${new Date().getFullYear()} BudgetBuddy`}</small></footer>
    </div>
  );
}

function Pricing() {
  const t = useT();
  const plans = [
    { name: "Free", price: "₺0", description: BILLING_ENABLED ? "Start with your full trial access." : "Every feature, free during launch.", features: ["Personal goals", "Family wishlists", "Shared shopping list", "Allowance plan"] },
    { name: "Core", price: "₺149", description: "For connected money management.", features: ["Everything in Free", "Accounts and receipt uploads", "CSV import and export", "Advanced reports"] , featured: true },
    { name: "Pro", price: "₺299", description: "For deeper analysis and guidance.", features: ["Everything in Core", "AI Assistant", "Voice questions", "Advanced reports"] },
  ];
  const comparisons = [
    ["Income and expense tracking", "included", "included", "included"],
    ["Basic dashboard and budgets", "included", "included", "included"],
    ["Accounts and receipt uploads", "trial", "included", "included"],
    ["Savings goals and family groups", "included", "included", "included"],
    ["Gift wishlists and shared shopping list", "included", "included", "included"],
    ["CSV import and data export", "trial", "included", "included"],
    ["Advanced reports and filters", "trial", "included", "included"],
    ["AI Assistant and insights", "trial", "trial", "included"],
    ["Voice questions", "trial", "trial", "included"],
  ] as const;

  // Until paid plans open, one card says everything is free; plans nobody can
  // buy yet, and a table comparing them, only made the page longer.
  if (!BILLING_ENABLED) {
    return (
      <section id="pricing" className="section">
        <header><span className="eyebrow">{t("Simple plans")}</span><h2>{t("Start free. Grow when you need to.")}</h2></header>
        <article className="launch-plan">
          <div>
            <span className="launch-plan-tag"><Sparkles aria-hidden="true" />{t("Free during launch")}</span>
            <strong>₺0<small>{t("/month")}</small></strong>
            <p>{t("Paid plans are not available yet. Every account can use all Budget Buddy features for free, including AI, voice, family groups and CSV tools. We will announce pricing before any paid plan starts.")}</p>
            <Button size="lg" asChild><Link href="/sign-up">{t("Start for free")} <ArrowRight /></Link></Button>
          </div>
          <ul>{comparisons.map(([feature]) => <li key={feature}><Check aria-hidden="true" />{t(feature)}</li>)}</ul>
        </article>
      </section>
    );
  }

  return (
    <section id="pricing" className="section">
      <header><span className="eyebrow">{t("Simple plans")}</span><h2>{t("Start free. Grow when you need to.")}</h2><p>{t("Compare each plan before choosing the features that fit your needs.")}</p></header>
      {BILLING_ENABLED
        ? <div className="trial-access" role="status"><span><Sparkles aria-hidden="true" />{t("Full access during your trial")}</span><p>{t("Every new account can use all Budget Buddy features during the trial, including AI, voice, family groups and CSV tools.")}</p></div>
        : <div className="trial-access" role="status"><span><Sparkles aria-hidden="true" />{t("Every feature is free during launch")}</span><p>{t("Paid plans are not available yet. Every account can use all Budget Buddy features for free, including AI, voice, family groups and CSV tools. We will announce pricing before any paid plan starts.")}</p></div>}
      <div className="prices">
        {plans.map((plan) => <article className={`plan-card ${plan.featured ? "hot" : ""}`} key={plan.name}>
          <div className="plan-card-top"><span>{t(plan.name)}</span>{BILLING_ENABLED ? plan.featured && <em>{t("Most popular")}</em> : plan.name !== "Free" && <em>{t("Coming soon")}</em>}</div>
          <strong>{BILLING_ENABLED || plan.name === "Free" ? <>{plan.price}<small>{t("/month")}</small></> : t("Coming soon")}</strong><p>{t(plan.description)}</p>
          {BILLING_ENABLED
            ? <Button variant={plan.featured ? "default" : "outline"} asChild><Link href="/sign-up">{t("Start full trial")}</Link></Button>
            : plan.name === "Free"
              ? <Button asChild><Link href="/sign-up">{t("Start for free")}</Link></Button>
              : <Button variant="outline" disabled aria-disabled="true">{t("Coming soon")}</Button>}
          <ul>{plan.features.map((feature) => <li key={feature}><Check />{t(feature)}</li>)}</ul>
        </article>)}
      </div>
      <div className="plan-comparison" role="region" aria-label={t("Plan feature comparison")} tabIndex={0}>
        <div className="plan-comparison-heading"><div><span>{t("Compare plans")}</span><h3>{t("Choose the plan that fits your routine")}</h3></div><small><Sparkles aria-hidden="true" />{t(BILLING_ENABLED ? "Trial access is active" : "Free during launch")}</small></div>
        <table>
          <thead>
            <tr><th scope="col">{t("Feature")}</th>{plans.map((plan) => <th scope="col" key={plan.name}>{t(plan.name)}</th>)}</tr>
          </thead>
          <tbody>
            {comparisons.map(([feature, ...availability]) => (
              <tr key={feature}>
                <th scope="row">{t(feature)}</th>
                {availability.map((access, index) => {
                  const isTrialAccess = access === "trial";
                  const status = isTrialAccess ? t(BILLING_ENABLED ? "Included in trial" : "Free during launch") : t("Included");
                  return <td key={plans[index].name} data-plan={t(plans[index].name)} aria-label={`${t(plans[index].name)}: ${status}`}><span className={isTrialAccess ? "trial-status" : "included-status"}>{isTrialAccess ? <Sparkles aria-hidden="true" /> : <Check aria-hidden="true" />}{status}</span></td>;
                })}
              </tr>
            ))}
          </tbody>
        </table>
      </div>
    </section>
  );
}
