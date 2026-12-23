"use client";

import { useState } from "react";
import { avatarIconPaths } from "@/lib/profile/avatar-icons";
import { initialsOf, type ProfileAvatarData } from "@/lib/profile/avatar";

export function ProfileAvatar({ name, avatar, className = "" }: { name: string; avatar?: ProfileAvatarData | null; className?: string }) {
  const [failedUrl, setFailedUrl] = useState<string | null>(null);
  const path = avatar?.icon && avatar.icon !== "initials" ? avatarIconPaths[avatar.icon] : undefined;
  return <span className={`profile-avatar ${className}`} data-avatar={avatar?.icon ?? "initials"} aria-hidden="true">
    {/* Private signed image URLs cannot use a public image optimizer/cache. */}
    {/* eslint-disable-next-line @next/next/no-img-element */}
    {avatar?.url && avatar.url !== failedUrl ? <img src={avatar.url} alt="" referrerPolicy="no-referrer" onError={() => setFailedUrl(avatar.url)} /> : path ? <svg viewBox="0 0 24 24" fill="currentColor" focusable="false"><path d={path} /></svg> : initialsOf(name)}
  </span>;
}
