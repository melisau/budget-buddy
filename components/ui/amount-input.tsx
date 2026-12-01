"use client";

import { useState, type ComponentProps } from "react";
import { Input } from "@/components/ui/input";
import { parseAmountInput } from "@/lib/finance/amount";

/** A plain number for the form, or "" while the text is not a clear amount. */
function normalize(text: string) {
  const amount = parseAmountInput(text);
  return Number.isFinite(amount) ? String(amount) : "";
}

/**
 * Amount field that understands 1.250,50. It keeps what the person typed and
 * hands the form a plain number. (A number field would read 1.250 as 1.25.)
 */
export function AmountInput({ value, onValue, ...props }: Omit<ComponentProps<typeof Input>, "value" | "onChange" | "type"> & { value: string; onValue: (value: string) => void }) {
  const [text, setText] = useState(value);
  const shown = normalize(text) === value ? text : value;
  return <Input {...props} type="text" inputMode="decimal" autoComplete="off" value={shown} aria-invalid={shown !== "" && value === "" ? true : undefined} onChange={(event) => { setText(event.target.value); onValue(normalize(event.target.value)); }} />;
}
