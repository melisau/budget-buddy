import assert from "node:assert/strict";
import { readFile } from "node:fs/promises";
import { beforeEach, test } from "node:test";
import { resetDatabase } from "./support/fake-supabase.ts";
import { setSignedInAuthUser } from "./support/fake-auth.ts";
import { avatarIcons, firstAvatarIcons } from "../lib/profile/avatar.ts";
import { avatarIconLabels, avatarIconPaths } from "../lib/profile/avatar-icons.ts";
import { localized } from "../lib/i18n/localized.ts";
import { GET } from "../app/api/account/avatar/route.ts";

const read = (path: string) => readFile(new URL(`../${path}`, import.meta.url), "utf8");

beforeEach(() => {
  resetDatabase({ users: [{ id: "u", auth_user_id: "auth", name: "Owner", avatar_icon: "initials", avatar_path: null }] });
  setSignedInAuthUser("auth");
});

test("the mobile app draws the same icons in the same order", async () => {
  const dart = await read("apps/mobile/lib/features/avatar_icons.dart");
  const mobile = [...dart.matchAll(/'([a-z]+)':\s+'([^']+)'/g)].map(([, key, path]) => [key, path]);
  assert.deepEqual(mobile, Object.entries(avatarIconPaths));
});

test("the database accepts every icon", async () => {
  const sql = await read("supabase/migrations/0041_more_avatar_icons.sql");
  const constraint = sql.match(/check \(avatar_icon in \(([^)]+)\)/)![1];
  const choices = sql.match(/select array\[([^\]]+)\]/)![1];
  for (const list of [constraint, choices]) {
    assert.deepEqual([...list.matchAll(/'([a-z]+)'/g)].map((match) => match[1]), avatarIcons);
  }
});

test("every icon has a path and a Turkish and German name", () => {
  for (const icon of avatarIcons) {
    if (icon !== "initials") assert.match(avatarIconPaths[icon], /^M/);
    assert.notEqual(avatarIconLabels[icon], "");
  }
  assert.equal(localized(avatarIconLabels.cat, "tr"), "Kedi");
  assert.equal(localized(avatarIconLabels.cat, "de"), "Katze");
});

test("before the migration only the first icons are offered", async () => {
  // The test database has no RPCs, like one without migration 0041.
  const body = await (await GET()).json() as { icon: string; icons: string[] };
  assert.equal(body.icon, "initials");
  assert.deepEqual(body.icons, firstAvatarIcons);
});
