import assert from "node:assert/strict";
import test, { beforeEach } from "node:test";
import { resetDatabase, rows } from "./support/fake-supabase.ts";
import { setSignedInAuthUser } from "./support/fake-auth.ts";
import { POST } from "../app/api/accounts/[accountId]/adjust/route.ts";
import { balanceAdjustment, sameBalance } from "../lib/finance/balance-adjustment.ts";
import { transferTitle } from "../lib/finance/transfer-title.ts";

test("a lower remaining amount records the difference as an expense", () => {
  assert.deepEqual(balanceAdjustment(300, 290), { type: "expense", amount: 10 });
  assert.deepEqual(balanceAdjustment(300.1, 299.99), { type: "expense", amount: 0.11 });
});

test("a higher remaining amount records income, an equal one records nothing", () => {
  assert.deepEqual(balanceAdjustment(300, 325.5), { type: "income", amount: 25.5 });
  assert.equal(balanceAdjustment(300, 300), null);
  assert.equal(balanceAdjustment(0.1 + 0.2, 0.3), null);
});

test("an overdrawn account is corrected the same way", () => {
  assert.deepEqual(balanceAdjustment(-1190, -1200), { type: "expense", amount: 10 });
});

test("balances that differ by less than a cent are the same", () => {
  assert.equal(sameBalance(0.1 + 0.2, 0.3), true);
  assert.equal(sameBalance(300, 299.99), false);
});

test("balance adjustments are named in the reader's language", () => {
  assert.equal(transferTitle("Balance adjustment", "tr"), "Bakiye düzeltme");
  assert.equal(transferTitle("Balance adjustment", "de"), "Saldokorrektur");
  assert.equal(transferTitle("Balance adjustment", "en"), "Balance adjustment");
});

const owner = "10000000-0000-4000-8000-000000000001";
const stranger = "10000000-0000-4000-8000-000000000002";
const adjust = (accountId: string, body: Record<string, unknown>) => POST(
  new Request(`https://app.example.test/api/accounts/${accountId}/adjust`, { method: "POST", headers: { Origin: "https://app.example.test", "Content-Type": "application/json" }, body: JSON.stringify(body) }),
  { params: Promise.resolve({ accountId }) },
);

beforeEach(() => {
  resetDatabase({
    users: [{ id: owner, auth_user_id: "auth-owner", name: "Owner" }, { id: stranger, auth_user_id: "auth-other", name: "Other" }],
    accounts: [{ id: "cash", user_id: owner, name: "Nakit", currency: "TRY", initial_balance: 500, archived_at: null }, { id: "theirs", user_id: stranger, name: "Theirs", currency: "TRY", initial_balance: 500, archived_at: null }],
    transactions: [{ id: "sent", user_id: owner, account_id: "cash", type: "expense", amount: 200, transaction_date: "2026-01-02" }],
    categories: [],
  });
  setSignedInAuthUser("auth-owner");
});

test("entering 290 when the app shows 300 records 10 as Other expenses", async () => {
  const response = await adjust("cash", { actualBalance: 290, expectedBalance: 300 });
  assert.equal(response.status, 201);
  const saved = rows("transactions").find((row) => row.title === "Balance adjustment");
  assert.equal(saved?.type, "expense");
  assert.equal(saved?.amount, 10);
  assert.equal(saved?.account_id, "cash");
  assert.equal(saved?.user_id, owner);
  assert.equal(rows("categories").find((row) => row.id === saved?.category_id)?.name, "Other expenses");
});

test("a higher amount records Other income and an equal one records nothing", async () => {
  assert.equal((await adjust("cash", { actualBalance: 300 })).status, 200);
  assert.equal(rows("transactions").length, 1);
  assert.equal((await adjust("cash", { actualBalance: 320, expectedBalance: 300 })).status, 201);
  const saved = rows("transactions").find((row) => row.title === "Balance adjustment");
  assert.deepEqual([saved?.type, saved?.amount], ["income", 20]);
  assert.equal(rows("categories")[0].name, "Other income");
});

test("a stale balance or a second tap saves nothing", async () => {
  assert.equal((await adjust("cash", { actualBalance: 290, expectedBalance: 300 })).status, 201);
  assert.equal((await adjust("cash", { actualBalance: 290, expectedBalance: 300 })).status, 409);
  assert.equal(rows("transactions").length, 2);
});

test("someone else's account and bad amounts are refused", async () => {
  assert.equal((await adjust("theirs", { actualBalance: 1 })).status, 404);
  assert.equal((await adjust("cash", { actualBalance: "abc" })).status, 400);
  assert.equal((await adjust("cash", {})).status, 400);
  assert.equal(rows("transactions").length, 1);
  setSignedInAuthUser(null);
  assert.equal((await adjust("cash", { actualBalance: 1 })).status, 401);
});
