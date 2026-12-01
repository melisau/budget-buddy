import { z } from "zod";
import { isRealDate, parseAmountInput, toMoney } from "@/lib/finance/amount";

export const transactionSchema = z.object({
  type: z.enum(["income", "expense"]),
  amount: z.coerce.number().transform(toMoney).pipe(z.number().positive("Amount must be greater than zero.")),
  title: z.string().trim().min(2, "Enter a short description.").max(160, "Description can contain at most 160 characters."),
  category: z.string().min(1, "Choose a category."),
  account: z.string().optional(),
  date: z.string().refine(isRealDate, "Choose a valid date."),
  note: z.string().trim().max(500, "Note can contain at most 500 characters.").optional(),
});

/** The web form: the amount is typed text such as 1.250,50. The API takes numbers. */
export const transactionFormSchema = transactionSchema.extend({
  amount: z.preprocess((value) => (typeof value === "string" ? parseAmountInput(value) : value), z.number().transform(toMoney).pipe(z.number().positive("Amount must be greater than zero."))),
});

export type TransactionInput = z.infer<typeof transactionSchema>;
/** What the form holds before validation (zod 4 types a coerced field's input as unknown). */
export type TransactionFormValues = z.input<typeof transactionFormSchema>;

export const transactionRequestSchema = transactionSchema.extend({
  account: z.union([z.literal(""), z.string().uuid("Choose a valid account.")]).optional().transform((value) => value || undefined),
  category: z.string().uuid("Choose a valid category."),
  familyGroupId: z.string().uuid().optional(),
  ownerUserId: z.string().uuid().optional(),
});
