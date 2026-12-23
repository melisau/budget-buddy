import type { TransactionType } from "@/types/finance";
import { toMoney } from "./amount.ts";

/** The longest description the import accepts, as in the import route. */
const MAX_TITLE = 160;

export interface ParsedCsvTransaction {
  rowNumber: number;
  title: string;
  category: string;
  accountName: string;
  /** TRY, EUR, USD or GBP when the file has it. */
  currency: string;
  transactionDate: string;
  amount: number;
  type: TransactionType;
}

export interface CsvImportIssue {
  rowNumber: number;
  message: string;
}

export interface CsvParseResult {
  transactions: ParsedCsvTransaction[];
  issues: CsvImportIssue[];
  delimiter: "," | ";";
}

type CsvRecord = Record<string, string>;

/** The rows that are left out, once each, with everything that is wrong with them. */
export function skippedRows(issues: readonly CsvImportIssue[]): { rowNumber: number; messages: string[] }[] {
  const rows = new Map<number, string[]>();
  for (const { rowNumber, message } of issues) rows.set(rowNumber, [...(rows.get(rowNumber) ?? []), message]);
  return [...rows].map(([rowNumber, messages]) => ({ rowNumber, messages }));
}

const headerAliases = {
  date: ["date", "transactiondate", "tarih", "islemtarihi"],
  title: ["description", "merchant", "title", "name", "aciklama", "satici", "islem"],
  amount: ["amount", "transactionamount", "tutar", "islemtutari", "miktar"],
  type: ["type", "transactiontype", "tur", "islemturu"],
  category: ["category", "kategori"],
  currency: ["currency", "parabirimi", "doviz"],
  accountName: ["account", "accountname", "hesap", "hesapadi"],
} as const;

function normalize(value: string) {
  return value
    .trim()
    .toLocaleLowerCase("tr-TR")
    .normalize("NFD")
    .replace(/[\u0300-\u036f]/g, "")
    .replace(/ı/g, "i")
    .replace(/[^a-z0-9]/g, "");
}

function getValue(record: CsvRecord, aliases: readonly string[]) {
  const entry = Object.entries(record).find(([key]) => aliases.includes(normalize(key)));
  return entry?.[1]?.trim() ?? "";
}

function splitCsvLine(line: string, delimiter: "," | ";") {
  const cells: string[] = [];
  let value = "";
  let quoted = false;

  for (let index = 0; index < line.length; index += 1) {
    const character = line[index];

    if (character === '"') {
      if (quoted && line[index + 1] === '"') {
        value += '"';
        index += 1;
      } else {
        quoted = !quoted;
      }
    } else if (character === delimiter && !quoted) {
      cells.push(value.trim());
      value = "";
    } else {
      value += character;
    }
  }

  cells.push(value.trim());
  return cells;
}

function parseAmount(value: string) {
  const cleaned = value.replace(/[^0-9,.-]/g, "").replace(/(?!^)-/g, "");

  if (!cleaned || cleaned === "-") return Number.NaN;

  const lastComma = cleaned.lastIndexOf(",");
  const lastDot = cleaned.lastIndexOf(".");
  const separatorIndex = Math.max(lastComma, lastDot);
  const separatorCount = (cleaned.match(/[,.]/g) ?? []).length;
  // 1.250 is a thousand and more, but 0.500 is half: no number is grouped after a lone zero.
  const grouped = separatorCount === 1 && cleaned.length - separatorIndex - 1 === 3 && !/^-?0?[,.]/.test(cleaned);
  const decimalIndex = grouped ? -1 : separatorIndex;
  const integerPart = (decimalIndex === -1 ? cleaned : cleaned.slice(0, decimalIndex)).replace(/[,.]/g, "");
  const fractionPart = decimalIndex === -1 ? "" : cleaned.slice(decimalIndex + 1).replace(/[,.]/g, "");

  return Number(`${integerPart}${fractionPart ? `.${fractionPart}` : ""}`);
}

function parseDate(value: string) {
  const normalized = value.trim();
  const iso = normalized.match(/^(\d{4})[-/.](\d{1,2})[-/.](\d{1,2})$/);
  const local = normalized.match(/^(\d{1,2})[-/.](\d{1,2})[-/.](\d{4})$/);
  const parts = iso ? [iso[1], iso[2], iso[3]] : local ? [local[3], local[2], local[1]] : null;

  if (!parts) return null;

  const [year, month, day] = parts;
  const date = new Date(`${year}-${month.padStart(2, "0")}-${day.padStart(2, "0")}T00:00:00Z`);

  if (Number.isNaN(date.valueOf()) || date.getUTCFullYear() !== Number(year) || date.getUTCMonth() !== Number(month) - 1 || date.getUTCDate() !== Number(day)) {
    return null;
  }

  return date.toISOString().slice(0, 10);
}

/** Null when neither the type nor the sign says it: a guess would turn spending into income. */
function inferType(value: string, amount: number, signed: boolean): TransactionType | null {
  const type = normalize(value);

  if ([ "income", "credit", "gelir", "alacak", "maas" ].includes(type)) return "income";
  if ([ "expense", "debit", "gider", "borc" ].includes(type)) return "expense";

  if (amount < 0) return "expense";
  return signed ? "income" : null;
}

function csvCurrency(value: string) {
  const code = value.trim().toUpperCase();
  return code === "TL" || code === "₺" ? "TRY" : ["TRY", "EUR", "USD", "GBP"].includes(code) ? code : "";
}

export function parseTransactionCsv(csv: string): CsvParseResult {
  // Numbered before empty lines are left out, so a row has the number a spreadsheet shows.
  const [header, ...lines] = csv.replace(/^\uFEFF/, "").split(/\r?\n/).map((text, index) => ({ text, rowNumber: index + 1 })).filter(({ text }) => text.trim());
  const headerText = header?.text ?? "";
  const delimiter: "," | ";" = headerText.split(";").length > headerText.split(",").length ? ";" : ",";
  const headers = splitCsvLine(headerText, delimiter);
  const transactions: ParsedCsvTransaction[] = [];
  const issues: CsvImportIssue[] = [];

  // With at least one negative amount, the sign tells income from spending.
  const signed = lines.some(({ text }) => {
    const cells = splitCsvLine(text, delimiter);
    return cells.length === headers.length && parseAmount(getValue(Object.fromEntries(headers.map((header, index) => [header, cells[index] ?? ""])), headerAliases.amount)) < 0;
  });

  lines.forEach(({ text, rowNumber }) => {
    const cells = splitCsvLine(text, delimiter);

    if (cells.length !== headers.length) {
      issues.push({ rowNumber, message: "Column count does not match the header." });
      return;
    }

    const record = Object.fromEntries(headers.map((header, cellIndex) => [header, cells[cellIndex] ?? ""]));
    const title = getValue(record, headerAliases.title);
    const rawAmount = getValue(record, headerAliases.amount);
    // NaN when the database cannot hold it, 0 when it is under a cent.
    const amount = toMoney(parseAmount(rawAmount));
    const transactionDate = parseDate(getValue(record, headerAliases.date));

    if (!title) issues.push({ rowNumber, message: "Description is required." });
    if (title.length > MAX_TITLE) issues.push({ rowNumber, message: "The description is too long (160 characters at most)." });
    if (!Number.isFinite(amount) || amount === 0) issues.push({ rowNumber, message: "Enter a valid non-zero amount." });
    if (!transactionDate) issues.push({ rowNumber, message: "Enter a valid date (YYYY-MM-DD, DD/MM/YYYY, or DD.MM.YYYY)." });

    if (!title || title.length > MAX_TITLE || !Number.isFinite(amount) || amount === 0 || !transactionDate) return;
    const type = inferType(getValue(record, headerAliases.type), amount, signed);
    if (!type) {
      issues.push({ rowNumber, message: "Add a type column (income or expense), or write expenses as negative amounts." });
      return;
    }

    transactions.push({
      rowNumber,
      title,
      category: getValue(record, headerAliases.category) || "Uncategorized",
      accountName: getValue(record, headerAliases.accountName) || "Everyday account",
      transactionDate,
      amount: Math.abs(amount),
      type,
      currency: csvCurrency(getValue(record, headerAliases.currency)),
    });
  });

  return { transactions, issues, delimiter };
}
