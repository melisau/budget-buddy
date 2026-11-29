export const occasions = ["birthday", "housewarming", "new_year", "other"] as const;
export type Occasion = typeof occasions[number];

export const wishlistColors = ["blue", "green", "yellow", "orange", "pink", "purple"] as const;
export type WishlistColor = typeof wishlistColors[number];

/** A known color, null for the default look ("" or null), undefined when invalid. */
export function parseWishlistColor(value: unknown): WishlistColor | null | undefined {
  if (value === "" || value === null) return null;
  return wishlistColors.find((color) => color === value);
}

export function safeProductUrl(value: unknown): string | null | undefined {
  if (value === "" || value === null || value === undefined) return null;
  if (typeof value !== "string" || value.length > 500) return undefined;
  try {
    const url = new URL(value);
    return url.protocol === "https:" || url.protocol === "http:" ? url.toString() : undefined;
  } catch { return undefined; }
}

// Share tokens are 24 random bytes encoded as base64url (32 characters).
const SHARE_TOKEN_PATTERN = /^[A-Za-z0-9_-]{32}$/;
export function isShareToken(value: unknown): value is string {
  return typeof value === "string" && SHARE_TOKEN_PATTERN.test(value);
}

// Read-only link viewers see wishes only: never who reserved what.
export function publicWishlistItem(item: { id: string; name: string; note: string; product_url: string | null }) {
  return { id: item.id, name: item.name, note: item.note, productUrl: safeProductUrl(item.product_url) ?? null };
}

export function visibleWishlistItem(item: { id: string; name: string; note: string; product_url: string | null; reserved_by_user_id: string | null }, ownerId: string, viewerId: string, surprise: boolean) {
  return {
    id: item.id, name: item.name, note: item.note, productUrl: item.product_url,
    reserved: ownerId === viewerId && surprise ? null : Boolean(item.reserved_by_user_id),
    reservedByMe: ownerId === viewerId ? false : item.reserved_by_user_id === viewerId,
  };
}

/** A positive price, null when empty, undefined when invalid. */
export function parseWishPrice(value: unknown): number | null | undefined {
  if (value === "" || value === null || value === undefined) return null;
  const price = typeof value === "string" || typeof value === "number" ? Number(value) : NaN;
  return Number.isFinite(price) && price > 0 && price <= 1_000_000_000 ? Math.round(price * 100) / 100 : undefined;
}

/** "trendyol.com" for a product link; null when it is not a web address. */
export function productHost(url: string | null): string | null {
  const safe = safeProductUrl(url);
  return safe ? new URL(safe).hostname.replace(/^www\./, "") : null;
}

/** Nearest occasion first, then lists without a date; past ones apart, latest first. */
export function groupWishlists<T extends { eventDate: string | null }>(lists: readonly T[], today: string): { current: T[]; past: T[] } {
  const isPast = (list: T) => list.eventDate !== null && list.eventDate < today;
  return {
    current: lists.filter((list) => !isPast(list)).sort((a, b) => (a.eventDate ?? "9999").localeCompare(b.eventDate ?? "9999")),
    past: lists.filter(isPast).sort((a, b) => (b.eventDate ?? "").localeCompare(a.eventDate ?? "")),
  };
}
