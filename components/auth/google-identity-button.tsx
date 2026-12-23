"use client";

import { useContext, useEffect, useRef, useState } from "react";
import { LanguageContext } from "@/components/providers/language-provider";
import { getSupabaseBrowserClient } from "@/lib/supabase/client";
import { createNoncePair, googleIdentityClientId, isTrustedWebActivity } from "@/lib/auth/google-identity";

type GoogleId = {
  initialize(options: Record<string, unknown>): void;
  renderButton(element: HTMLElement, options: Record<string, unknown>): void;
};
declare global {
  interface Window { google?: { accounts: { id: GoogleId } } }
}

const SCRIPT_SRC = "https://accounts.google.com/gsi/client";
const BUTTON_TIMEOUT = 8000;
/** The failure text in the page language (read from <html lang> inside the Google callback). */
function failedText() {
  const lang = typeof document === "undefined" ? "tr" : document.documentElement.lang;
  return lang === "en" ? "Google sign-in could not be completed. Please try again." : lang === "de" ? "Die Anmeldung mit Google konnte nicht abgeschlossen werden. Bitte versuche es erneut." : "Google ile giriş tamamlanamadı. Lütfen tekrar deneyin.";
}

function loadScript(): Promise<void> {
  if (window.google?.accounts?.id) return Promise.resolve();
  return new Promise((resolve, reject) => {
    const existing = document.querySelector<HTMLScriptElement>(`script[src="${SCRIPT_SRC}"]`);
    const script = existing ?? Object.assign(document.createElement("script"), { src: SCRIPT_SRC, async: true, defer: true });
    script.addEventListener("load", () => resolve(), { once: true });
    script.addEventListener("error", () => reject(new Error("gsi_load_failed")), { once: true });
    if (!existing) document.head.appendChild(script);
  });
}

/**
 * Renders Google's own button on our domain. Calls onUnavailable when GIS cannot be used
 * (no client ID, Android TWA, script blocked or too slow, nothing drawn) so the caller shows the
 * redirect button instead, and onPressed once the button is pressed, so the caller can offer the
 * redirect to people whose Google window does not open.
 */
export function GoogleIdentityButton({ redirectTo, mode, onUnavailable, onPressed, onError }: {
  redirectTo: string;
  mode: "sign-in" | "sign-up";
  onUnavailable: () => void;
  onPressed: () => void;
  onError: (message: string) => void;
}) {
  const { language } = useContext(LanguageContext);
  const container = useRef<HTMLDivElement>(null);
  const [ready, setReady] = useState(false);
  const callbacks = useRef({ onUnavailable, onPressed, onError });
  useEffect(() => { callbacks.current = { onUnavailable, onPressed, onError }; });

  useEffect(() => {
    const clientId = googleIdentityClientId();
    if (!clientId || isTrustedWebActivity(document.referrer)) { callbacks.current.onUnavailable(); return; }
    let cancelled = false;
    // Nobody is left without a way in: no visible button after a while means the redirect button.
    const giveUp = window.setTimeout(() => {
      const drawn = container.current?.firstElementChild;
      if (!drawn || drawn.getBoundingClientRect().height < 20) callbacks.current.onUnavailable();
    }, BUTTON_TIMEOUT);
    // The button lives in Google's frame, so a press is also seen as the focus moving into it.
    const pressed = () => { if (container.current?.contains(document.activeElement)) callbacks.current.onPressed(); };
    window.addEventListener("blur", pressed);
    (async () => {
      try {
        const [{ raw, hashed }] = await Promise.all([createNoncePair(), loadScript()]);
        const id = window.google?.accounts?.id;
        if (cancelled) return;
        if (!id || !container.current) { callbacks.current.onUnavailable(); return; }
        id.initialize({
          client_id: clientId,
          nonce: hashed,
          callback: async ({ credential }: { credential?: string }) => {
            if (!credential) { callbacks.current.onError(failedText()); return; }
            const { error } = await getSupabaseBrowserClient().auth.signInWithIdToken({ provider: "google", token: credential, nonce: raw });
            if (error) { callbacks.current.onError(failedText()); return; }
            // Replace, so Back does not return to the used sign-in page.
            window.location.replace(redirectTo);
          },
        });
        container.current.replaceChildren();
        id.renderButton(container.current, {
          type: "standard", theme: "outline", size: "large", shape: "rectangular",
          text: mode === "sign-up" ? "signup_with" : "continue_with", locale: language,
          width: Math.min(container.current.offsetWidth || 400, 400),
          click_listener: () => callbacks.current.onPressed(),
        });
        setReady(true);
      } catch {
        if (!cancelled) callbacks.current.onUnavailable();
      }
    })();
    return () => { cancelled = true; window.clearTimeout(giveUp); window.removeEventListener("blur", pressed); };
  }, [redirectTo, mode, language]);

  return <div ref={container} className="flex min-h-[44px] w-full justify-center" aria-busy={!ready} />;
}
