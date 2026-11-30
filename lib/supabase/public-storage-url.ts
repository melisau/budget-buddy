/**
 * Storage builds signed links from the address the server talks to. When that
 * is an internal one (SUPABASE_URL), browsers need the public address instead.
 */
export function publicStorageUrl(
  signedUrl: string,
  internalBase = process.env.SUPABASE_URL,
  publicBase = process.env.NEXT_PUBLIC_SUPABASE_URL,
): string {
  if (!internalBase || !publicBase) return signedUrl;
  const internal = internalBase.replace(/\/+$/, "");
  return signedUrl.startsWith(`${internal}/`) ? publicBase.replace(/\/+$/, "") + signedUrl.slice(internal.length) : signedUrl;
}
