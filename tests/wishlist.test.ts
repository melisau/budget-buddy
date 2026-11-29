import assert from "node:assert/strict";
import test from "node:test";
import { groupWishlists, parseWishlistColor, parseWishPrice, productHost, isShareToken, publicWishlistItem, safeProductUrl, visibleWishlistItem } from "../lib/finance/wishlist.ts";
import { PLANS } from "../lib/billing/plans.ts";

test("surprise mode never sends reservation state to its owner", () => {
  const item = { id: "wish", name: "Book", note: "Blue cover", product_url: null, reserved_by_user_id: "giver" };
  assert.deepEqual(visibleWishlistItem(item, "owner", "owner", true), { id: "wish", name: "Book", note: "Blue cover", productUrl: null, reserved: null, reservedByMe: false });
  assert.equal(visibleWishlistItem(item, "owner", "other", true).reserved, true);
  assert.equal(visibleWishlistItem(item, "owner", "giver", true).reservedByMe, true);
  assert.equal(visibleWishlistItem(item, "owner", "owner", false).reserved, true);
});

test("wish links accept only ordinary web URLs", () => {
  assert.equal(safeProductUrl("javascript:alert(1)"), undefined);
  assert.equal(safeProductUrl("data:text/html,hello"), undefined);
  assert.equal(safeProductUrl("https://example.com/gift"), "https://example.com/gift");
  assert.equal(safeProductUrl(""), null);
});

test("wishlists and first goals belong to the free plan", () => {
  assert.ok(PLANS.free.features.includes("Family wishlists"));
  assert.ok(PLANS.free.features.includes("Personal goals"));
});

test("share tokens must be 32 base64url characters", () => {
  assert.equal(isShareToken("A".repeat(32)), true);
  assert.equal(isShareToken("abc_DEF-123".padEnd(32, "x")), true);
  assert.equal(isShareToken("A".repeat(31)), false);
  assert.equal(isShareToken("A".repeat(31) + "/"), false);
  assert.equal(isShareToken(undefined), false);
});

test("link viewers never see reservations", () => {
  const item = { id: "wish", name: "Book", note: "", product_url: "javascript:alert(1)", reserved_by_user_id: "giver" };
  const visible = publicWishlistItem(item);
  assert.deepEqual(visible, { id: "wish", name: "Book", note: "", productUrl: null });
  assert.equal("reserved" in visible, false);
});

test("wishlist colors are limited to the known ones", () => {
  assert.equal(parseWishlistColor("pink"), "pink");
  assert.equal(parseWishlistColor(null), null);
  assert.equal(parseWishlistColor(""), null);
  assert.equal(parseWishlistColor("red; background:url(x)"), undefined);
  assert.equal(parseWishlistColor(undefined), undefined);
});

test("wish prices are positive amounts or empty", () => {
  assert.equal(parseWishPrice("1299.999"), 1300);
  assert.equal(parseWishPrice(""), null);
  assert.equal(parseWishPrice(undefined), null);
  for (const bad of ["abc", 0, -5, 2_000_000_000, {}, true]) assert.equal(parseWishPrice(bad), undefined);
});

test("the shop name comes from a safe product link only", () => {
  assert.equal(productHost("https://www.trendyol.com/x?y=1"), "trendyol.com");
  assert.equal(productHost("javascript:alert(1)"), null);
  assert.equal(productHost(null), null);
});

test("lists are ordered by the nearest occasion and past ones are apart", () => {
  const list = (eventDate: string | null) => ({ eventDate });
  const { current, past } = groupWishlists([list(null), list("2027-07-29"), list("2026-11-21"), list("2026-12-31"), list("2026-11-30")], "2026-11-30");
  assert.deepEqual(current.map((item) => item.eventDate), ["2026-11-30", "2026-12-31", "2027-07-29", null]);
  assert.deepEqual(past.map((item) => item.eventDate), ["2026-11-21"]);
});
