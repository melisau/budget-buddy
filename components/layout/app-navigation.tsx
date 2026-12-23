"use client";
import {localeOf} from "@/lib/i18n/localized";
import { useAuthUser } from "@/components/providers/auth-provider";
import {useContext,useEffect,useState,type ReactNode} from "react";
import {ChartNoAxesCombined,ChevronRight,Gift,Landmark,LayoutDashboard,ReceiptText,Repeat,Settings,Sparkles,Users} from "lucide-react";
import {Progress} from "@/components/ui/progress";
import {Sheet,SheetClose,SheetContent,SheetDescription,SheetHeader,SheetTitle,SheetTrigger} from "@/components/ui/sheet";
import {LanguageContext,LanguageSelect,useT} from "@/components/providers/language-provider";
import {Logo} from "@/components/layout/logo";
import {NotificationBell} from "@/components/layout/notification-bell";
import { SavingsJarIcon } from "@/components/budgetbuddy/savings-jar-icon";
import { AddTransaction } from "@/components/budgetbuddy/shared";
import { BILLING_ENABLED } from "@/lib/billing/launch";
import { AccountBalanceOutlined, AddIcon, ArrowBack, AutoAwesomeFilled, AutoAwesomeOutlined, CardGiftcardOutlined, EventRepeat, Groups, HomeFilled, HomeOutlined, Insights, MoreHoriz, PieChartOutline, ReceiptLongFilled, ReceiptLongOutlined, SettingsOutlined, TrackChanges } from "@/components/brand/material-icons";

export type AppView="dashboard"|"family"|"wishlists"|"transactions"|"recurring"|"budgets"|"accounts"|"goals"|"analytics"|"assistant"|"settings";
type Navigate=(view:AppView|"landing")=>void;
type Prefetch=(view:AppView)=>void;

export const APP_NAVIGATION=[
 ["dashboard","Dashboard",LayoutDashboard],
 ["family","Family Group",Users],
 ["wishlists","Wishlists",Gift],
 ["transactions","Transactions",ReceiptText],
 ["recurring","Recurring",Repeat],
 ["budgets","Budgets and goals",SavingsJarIcon],
 ["accounts","Accounts",Landmark],
 ["analytics","Analytics",ChartNoAxesCombined],
 ["assistant","AI Assistant",Sparkles],
 ["settings","Settings",Settings],
] as const;

/** Goals share the "Budgets and goals" menu entry. */
const navId=(view:AppView):AppView=>view==="goals"?"budgets":view;

export function AppSidebar({view,go,prefetch}:{view:AppView;go:Navigate;prefetch?:Prefetch}){
 const t=useT();
 const {user}=useAuthUser();
 const displayName=typeof user?.user_metadata.full_name === "string" ? user.user_metadata.full_name : user?.email||"BudgetBuddy";
 const email=user?.email||"";
 return <aside className="sidebar">
  <Logo go={()=>go("dashboard")}/>
  <small>{t("WORKSPACE")}</small>
  <nav aria-label={t("Main navigation")}>{APP_NAVIGATION.map(([id,label,Icon])=>
   <button type="button" className={navId(view)===id?"active":""} aria-current={navId(view)===id?"page":undefined} onClick={()=>go(id)} onMouseEnter={()=>prefetch?.(id)} onFocus={()=>prefetch?.(id)} key={id}><Icon aria-hidden="true"/>{t(label)}{id==="assistant"&&<em>AI</em>}</button>
  )}</nav>
  {BILLING_ENABLED
   ? <div className="plan"><b><Sparkles aria-hidden="true"/>{t("Core plan")}</b><small>{t("12 days in trial")}</small><Progress value={60} aria-label={t("Trial progress")} /><button type="button" onClick={()=>go("settings")}>{t("View plan")}<ChevronRight aria-hidden="true"/></button></div>
   : <div className="plan"><b><Sparkles aria-hidden="true"/>{t("Free during launch")}</b><small>{t("Every feature is free during launch")}</small></div>}
  <div className="profile"><button type="button" onClick={()=>go("settings")} aria-label={t("Manage account")}><Settings aria-hidden="true"/></button><b>{displayName}<small>{email}</small></b></div>
 </aside>;
}

/** The tabs of the phone navigation; every other page opens from More. */
const MOBILE_TABS:AppView[]=["dashboard","transactions","assistant"];
/** Page titles on phones, as the mobile app names them. */
const MOBILE_TITLES:Partial<Record<AppView,string>>={budgets:"Budgets",goals:"Goals",analytics:"Analysis"};
/** The More list, with the mobile app's headings, names and icons (more.dart). */
const MORE_GROUPS=[
 ["Money",[["accounts","Accounts",AccountBalanceOutlined],["recurring","Recurring",EventRepeat]]],
 ["Planning",[["budgets","Budgets",PieChartOutline],["goals","Goals",TrackChanges],["analytics","Analysis",Insights]]],
 ["Family",[["family","Family Group",Groups],["wishlists","Wishlists",CardGiftcardOutlined]]],
 ["App",[["settings","Settings",SettingsOutlined]]],
] as const;
const OPEN_MORE_EVENT="budgetbuddy-open-more";

export function AppHeader({view,quickAdd}:{view:AppView;quickAdd:ReactNode}){
 const t=useT();
 const {language}=useContext(LanguageContext);
 const label=APP_NAVIGATION.find(([id])=>id===navId(view))?.[1]??"Dashboard";
 const locale=localeOf(language);
 const today=new Intl.DateTimeFormat(locale,{weekday:"long",day:"numeric",month:"long",timeZone:"Europe/Istanbul"}).format(new Date());
 const moreView=!MOBILE_TABS.includes(view);
 return <header>
  <div className="header-page-title"><h1>{t(label)}</h1>{view==="dashboard"&&<p>{today}</p>}</div>
  {/* Phones: the page title as in the mobile app, with a way back to the More list for its pages. */}
  <div className="mobile-header-title">{moreView&&<button type="button" className="mobile-back" aria-label={t("Back to More")} onClick={()=>window.dispatchEvent(new Event(OPEN_MORE_EVENT))}><ArrowBack/></button>}<h1>{t(MOBILE_TITLES[view]??label)}</h1></div>
  <NotificationBell/>
  <LanguageSelect/>
  {quickAdd}
 </header>;
}

export function MobileNavigation({view,go,prefetch}:{view:AppView;go:Navigate;prefetch?:Prefetch}){
 const t=useT();
 const [moreOpen,setMoreOpen]=useState(false);
 // Material icons, as in the mobile app: outlined, and filled on the open page.
 const items=[["dashboard","Home",HomeOutlined,HomeFilled],["transactions","Transactions",ReceiptLongOutlined,ReceiptLongFilled],["add","Add",AddIcon,AddIcon],["assistant","AI Assistant",AutoAwesomeOutlined,AutoAwesomeFilled]] as const;
 useEffect(()=>{
  const open=()=>setMoreOpen(true);
  window.addEventListener(OPEN_MORE_EVENT,open);
  return ()=>window.removeEventListener(OPEN_MORE_EVENT,open);
 },[]);
 const moreActive=!MOBILE_TABS.includes(view);
 const navigate=(destination:AppView)=>{
  setMoreOpen(false);
  go(destination);
 };
 return <nav className="bottom" aria-label={t("Mobile navigation")}>{items.map(([id,label,Icon,ActiveIcon])=>
  id === "add" ? <AddTransaction key={id} trigger={<button type="button" className="add"><Icon aria-hidden="true"/>{t(label)}</button>} /> : <button type="button" className={view===id?"active":""} aria-current={view===id?"page":undefined} onClick={()=>go(id)} onPointerEnter={()=>prefetch?.(id)} onFocus={()=>prefetch?.(id)} key={id}>{view===id?<ActiveIcon aria-hidden="true"/>:<Icon aria-hidden="true"/>}{t(label)}</button>
 )}<Sheet open={moreOpen} onOpenChange={setMoreOpen}>
  <SheetTrigger asChild><button type="button" className={moreActive?"active":""} aria-expanded={moreOpen}><MoreHoriz aria-hidden="true"/>{t("More")}</button></SheetTrigger>
  <SheetContent side="bottom" className="mobile-more-sheet" showCloseButton={false}>
   <SheetHeader><SheetTitle>{t("More")}</SheetTitle><SheetDescription>{t("Manage your money with confidence.")}</SheetDescription></SheetHeader>
   <div className="mobile-more-list">{MORE_GROUPS.map(([title,items])=><section key={title} aria-label={t(title)}><h3>{t(title)}</h3><div>{items.map(([id,label,Icon])=><button type="button" className={view===id?"active":""} aria-current={view===id?"page":undefined} onClick={()=>navigate(id)} onPointerEnter={()=>prefetch?.(id)} onFocus={()=>prefetch?.(id)} key={id}><Icon aria-hidden="true"/><span>{t(label)}</span><ChevronRight aria-hidden="true"/></button>)}</div></section>)}</div>
   <SheetClose asChild><button type="button" className="mobile-more-close">{t("Close")}</button></SheetClose>
  </SheetContent>
 </Sheet></nav>;
}
