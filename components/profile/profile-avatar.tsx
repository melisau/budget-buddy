"use client";

import { useState } from "react";
import { CrueltyFree, Landscape, LocalFlorist, Pets, WbSunny } from "@/components/brand/material-icons";
import { initialsOf, type ProfileAvatarData } from "@/lib/profile/avatar";

// The mobile app's icons for the same choices (apps/mobile/lib/features/avatar.dart), so an account looks the same everywhere.
const icons = { cat: Pets, dog: CrueltyFree, flower: LocalFlorist, sun: WbSunny, mountain: Landscape };

export function ProfileAvatar({ name, avatar, className = "" }: { name: string; avatar?: ProfileAvatarData | null; className?: string }) {
  const [failedUrl, setFailedUrl] = useState<string | null>(null);
  const Icon = avatar?.icon && avatar.icon !== "initials" ? icons[avatar.icon] : undefined;
  return <span className={`profile-avatar ${className}`} data-avatar={avatar?.icon ?? "initials"} aria-hidden="true">
    {/* Private signed image URLs cannot use a public image optimizer/cache. */}
    {/* eslint-disable-next-line @next/next/no-img-element */}
    {avatar?.url && avatar.url !== failedUrl ? <img src={avatar.url} alt="" referrerPolicy="no-referrer" onError={() => setFailedUrl(avatar.url)} /> : Icon ? <Icon /> : initialsOf(name)}
  </span>;
}
