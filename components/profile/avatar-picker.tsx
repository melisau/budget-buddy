"use client";

import { useCallback, useContext, useEffect, useRef, useState } from "react";
import { Camera, Check } from "lucide-react";
import { toast } from "@/lib/toast";
import { ProfileAvatar } from "./profile-avatar";
import { firstAvatarIcons, type AvatarIcon, type ProfileAvatarData } from "@/lib/profile/avatar";
import { avatarIconLabels } from "@/lib/profile/avatar-icons";
import { notifyFinanceDataChanged } from "@/lib/finance/data-events";
import { LanguageContext } from "@/components/providers/language-provider";
import { Button } from "@/components/ui/button";
import { localized } from "@/lib/i18n/localized";

async function preparePhoto(file: File) {
  if (!["image/jpeg", "image/png", "image/webp"].includes(file.type) || file.size > 5 * 1024 * 1024) throw new Error();
  const image = await createImageBitmap(file);
  try {
    if (!image.width || !image.height || image.width > 8192 || image.height > 8192) throw new Error();
    const canvas = document.createElement("canvas");
    canvas.width = canvas.height = 256;
    const context = canvas.getContext("2d");
    if (!context) throw new Error();
    const edge = Math.min(image.width, image.height);
    context.drawImage(image, (image.width - edge) / 2, (image.height - edge) / 2, edge, edge, 0, 0, 256, 256);
    const blob = await new Promise<Blob | null>((resolve) => canvas.toBlob(resolve, "image/webp", 0.9));
    if (!blob) throw new Error();
    return new File([blob], "avatar.webp", { type: blob.type });
  } finally { image.close(); }
}

export function useOwnAvatar() {
  const [avatar, setAvatar] = useState<ProfileAvatarData & { icons?: AvatarIcon[] } | null>(null);
  const reload = useCallback(async () => {
    try {
      const response = await fetch("/api/account/avatar", { cache: "no-store" });
      if (response.ok) setAvatar(await response.json() as ProfileAvatarData & { icons?: AvatarIcon[] });
    } catch { /* Keep initials when the profile picture is unavailable. */ }
  }, []);
  useEffect(() => {
    const timeout = window.setTimeout(() => void reload(), 0);
    window.addEventListener("budgetbuddy:avatar-updated", reload);
    return () => { window.clearTimeout(timeout); window.removeEventListener("budgetbuddy:avatar-updated", reload); };
  }, [reload]);
  return avatar;
}

export function AvatarPicker({ name }: { name: string }) {
  useContext(LanguageContext); // re-render when the language changes
  const avatar = useOwnAvatar();
  const input = useRef<HTMLInputElement>(null);
  const [busy, setBusy] = useState(false);

  async function save(selection: AvatarIcon | File) {
    setBusy(true);
    try {
      let body: FormData | string;
      if (typeof selection === "string") body = JSON.stringify({ icon: selection });
      else { body = new FormData(); body.set("file", await preparePhoto(selection)); }
      const response = await fetch("/api/account/avatar", { method: typeof selection === "string" ? "PATCH" : "POST", headers: typeof body === "string" ? { "Content-Type": "application/json" } : undefined, body });
      if (!response.ok) throw new Error();
      window.dispatchEvent(new Event("budgetbuddy:avatar-updated"));
      notifyFinanceDataChanged();
      toast.success(localized("Profile picture updated."));
    } catch { toast.error(localized("Unable to save. Choose a JPG, PNG or WebP up to 5 MB and retry.")); }
    finally { setBusy(false); if (input.current) input.current.value = ""; }
  }

  return <div className="avatar-picker" aria-busy={busy}>
    <div className="avatar-picker-preview"><ProfileAvatar name={name} avatar={avatar} /><div><b>{localized("Your profile picture")}</b><p>{localized("Upload a photo or choose an icon.")}</p><Button type="button" variant="outline" size="sm" disabled={busy} onClick={() => input.current?.click()}><Camera data-icon="inline-start" />{localized("Upload photo")}</Button></div></div>
    <input ref={input} type="file" accept="image/jpeg,image/png,image/webp" className="sr-only" aria-label={localized("Profile photo")} disabled={busy} onChange={(event) => { const file = event.target.files?.[0]; if (file) void save(file); }} />
    <div className="avatar-icon-options" role="group" aria-label={localized("Default profile icons")}>{(avatar?.icons ?? firstAvatarIcons).map((icon) => <button type="button" key={icon} disabled={busy} aria-label={localized(avatarIconLabels[icon])} title={localized(avatarIconLabels[icon])} aria-pressed={avatar?.icon === icon && !avatar.url} onClick={() => void save(icon)}><ProfileAvatar name={name} avatar={{ icon, url: null }} />{avatar?.icon === icon && !avatar.url && <Check className="avatar-selected-check" aria-hidden="true" />}</button>)}</div>
    {busy && <small role="status">{localized("Saving…")}</small>}
  </div>;
}
