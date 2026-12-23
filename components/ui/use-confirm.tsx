"use client";

import { useRef, useState } from "react";
import { AlertDialog, AlertDialogAction, AlertDialogCancel, AlertDialogContent, AlertDialogDescription, AlertDialogFooter, AlertDialogHeader, AlertDialogTitle } from "@/components/ui/alert-dialog";
import { localized } from "@/lib/i18n/localized";

type Question = { text: string; action: string; destructive: boolean };

/**
 * The app's own window instead of `window.confirm`:
 * `const [confirm, confirmDialog] = useConfirm()`, render `confirmDialog`, then
 * `if (await confirm("Delete this? It cannot be undone.", "Delete")) …`.
 * The question becomes the title and the rest the explanation. Texts are already translated.
 */
export function useConfirm() {
  const [open, setOpen] = useState(false);
  // Kept while the window closes, so its text does not vanish first.
  const [question, setQuestion] = useState<Question | null>(null);
  const answer = useRef<(ok: boolean) => void>(null);

  const confirm = (text: string, action: string, destructive = true) => {
    setQuestion({ text, action, destructive });
    setOpen(true);
    return new Promise<boolean>((resolve) => { answer.current = resolve; });
  };
  const close = (ok: boolean) => {
    setOpen(false);
    answer.current?.(ok);
    answer.current = null;
  };

  const end = question ? question.text.indexOf("?") + 1 : 0;
  const rest = question?.text.slice(end).trim();
  const dialog = <AlertDialog open={open} onOpenChange={(next) => { if (!next) close(false); }}>
    <AlertDialogContent {...(rest ? {} : { "aria-describedby": undefined })}>
      <AlertDialogHeader>
        <AlertDialogTitle>{question?.text.slice(0, end)}</AlertDialogTitle>
        {rest && <AlertDialogDescription>{rest}</AlertDialogDescription>}
      </AlertDialogHeader>
      <AlertDialogFooter>
        <AlertDialogCancel>{localized("Cancel")}</AlertDialogCancel>
        <AlertDialogAction variant={question?.destructive ? "destructive" : "default"} onClick={() => close(true)}>{question?.action}</AlertDialogAction>
      </AlertDialogFooter>
    </AlertDialogContent>
  </AlertDialog>;
  return [confirm, dialog] as const;
}
