"use client";
import {createContext,useContext,useEffect,useSyncExternalStore,type ReactNode} from "react";
import {Select,SelectContent,SelectItem,SelectTrigger,SelectValue} from "@/components/ui/select";
import {isLanguage,localized,setCurrentLanguage,type Language} from "@/lib/i18n/localized";
export type {Language};
export const LanguageContext=createContext<{language:Language;setLanguage:(language:Language)=>void}>({language:"en",setLanguage:()=>{}});
export const useT=()=>{const {language}=useContext(LanguageContext);return (text:string)=>localized(text,language)};
export function LanguageSelect(){const {language,setLanguage}=useContext(LanguageContext);return <Select value={language} onValueChange={value=>setLanguage(value as Language)}><SelectTrigger className="language-select" aria-label={localized("Select language",language)}><SelectValue/></SelectTrigger><SelectContent position="popper" align="end" sideOffset={6}><SelectItem value="en">EN</SelectItem><SelectItem value="tr">TR</SelectItem><SelectItem value="de">DE</SelectItem></SelectContent></Select>}

const languageEvent="budgetbuddy-language-change";
let fallbackLanguage:Language="en";
export function readLanguage():Language{
 try {
  const saved=window.localStorage.getItem("budgetbuddy-language");
  return isLanguage(saved)?saved:fallbackLanguage;
 } catch { return fallbackLanguage; }
}
function subscribe(onChange:()=>void){
 window.addEventListener(languageEvent,onChange);
 window.addEventListener("storage",onChange);
 return ()=>{
  window.removeEventListener(languageEvent,onChange);
  window.removeEventListener("storage",onChange);
 };
}
export function hasSavedLanguage():boolean{
 try {const saved=window.localStorage.getItem("budgetbuddy-language");return isLanguage(saved);} catch { return false; }
}
export function setLanguage(next:Language){
 fallbackLanguage=next;
 try {window.localStorage.setItem("budgetbuddy-language",next);} catch {}
 window.dispatchEvent(new Event(languageEvent));
}
export function LanguageProvider({children}:{children:ReactNode}){
 const language=useSyncExternalStore(subscribe,readLanguage,()=>"en" as Language);
 setCurrentLanguage(language);
 useEffect(()=>{if(!document.documentElement.dataset.langLocked) document.documentElement.lang=language;},[language]);
 return <LanguageContext.Provider value={{language,setLanguage}}>{children}</LanguageContext.Provider>;
}
