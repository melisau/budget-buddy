import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import test from "node:test";
import { signedInDestination } from "../lib/auth/signed-in-destination.ts";

const source = (path: string) => readFileSync(new URL(`../${path}`, import.meta.url), "utf8");
const user = { id: "20000000-0000-4000-8000-000000000001" };

test("signed-out and invalid sessions keep the form, so no redirect loop is possible", () => {
  assert.equal(signedInDestination({ user: null, secondStepPending: false }, "/dashboard"), null);
  assert.equal(signedInDestination({ user: null, secondStepPending: true }, "/family"), null);
});

test("a signed-in visitor goes to the requested page", () => {
  assert.equal(signedInDestination({ user, secondStepPending: false }, "/dashboard"), "/dashboard");
  assert.equal(signedInDestination({ user, secondStepPending: false }, "/family"), "/family");
});

test("a pending second step goes to the code page and keeps the requested page", () => {
  assert.equal(signedInDestination({ user, secondStepPending: true }, "/family"), "/auth/two-step?redirect=%2Ffamily");
});

test("sign-in and sign-up check the session before showing the form", () => {
  for (const page of ["app/sign-in/page.tsx", "app/sign-up/page.tsx"]) {
    assert.match(source(page), /signedInDestination\(await getAuthState\(\), destination\)[\s\S]*<AuthPage/);
  }
});

test("the used sign-in form does not stay behind Back, also when restored from memory", () => {
  const form = source("components/auth/auth-page.tsx");
  assert.match(form, /if \(mode === "sign-in"\) window\.history\.replaceState\(/);
  assert.match(form, /if \(event\.persisted\) window\.location\.reload\(\)/);
  for (const path of ["components/auth/google-identity-button.tsx", "components/auth/two-step-challenge.tsx"]) {
    assert.doesNotMatch(source(path), /location\.assign\(/);
  }
});
