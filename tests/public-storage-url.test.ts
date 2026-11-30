import assert from "node:assert/strict";
import test from "node:test";
import { publicStorageUrl } from "../lib/supabase/public-storage-url.ts";

const signed = "http://gateway:8000/storage/v1/object/sign/budgetbuddy-receipts/a.png?token=x";

test("an internal signed link gets the public address", () => {
  assert.equal(
    publicStorageUrl(signed, "http://gateway:8000/", "https://auth.example.test/"),
    "https://auth.example.test/storage/v1/object/sign/budgetbuddy-receipts/a.png?token=x",
  );
});

test("links stay as they are when there is no separate internal address", () => {
  assert.equal(publicStorageUrl(signed, "", "https://auth.example.test"), signed);
  assert.equal(publicStorageUrl(signed, "http://gateway", "https://auth.example.test"), signed);
  assert.equal(publicStorageUrl(signed, "http://gateway:8000", "http://gateway:8000"), signed);
});
