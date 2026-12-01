import { toast as sonner } from "sonner";
import { apiErrorText } from "@/lib/i18n/api-errors";

/** Toasts; API errors are shown in the reader's language. */
export const toast = Object.assign((...args: Parameters<typeof sonner>) => sonner(...args), sonner, {
  error: ((message, data) => sonner.error(typeof message === "string" ? apiErrorText(message) : message, data)) as typeof sonner.error,
});
