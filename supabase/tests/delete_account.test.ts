// Run by supabase/test.sh with Node, against a fake Supabase.
import assert from "node:assert/strict";
import { test } from "node:test";
import { handle } from "../functions/delete-account/handler.ts";

function fake(files: string[], options: { failRemove?: boolean; gone?: boolean } = {}) {
  const state = { files: new Set(files), deleted: [] as string[] };
  const admin = {
    auth: {
      getUser: (token: string) =>
        options.gone ? { data: { user: null }, error: { code: "user_not_found" } }
        : token === "ana-token" ? { data: { user: { id: "ana" } }, error: null }
        : { data: { user: null }, error: { code: "bad_jwt" } },
      admin: { deleteUser: (id: string) => (state.deleted.push(id), { error: null }) },
    },
    storage: {
      from: () => ({
        list: (folder: string, { limit }: { limit: number }) => {
          const names = [...state.files].filter((f) => f.startsWith(folder + "/")).map((f) => f.slice(folder.length + 1).split("/")[0]);
          return { data: [...new Set(names)].slice(0, limit).map((name) => ({ name })), error: null };
        },
        remove: (paths: string[]) => {
          if (options.failRemove) return { data: null, error: new Error("down") };
          paths.forEach((p) => state.files.delete(p));
          return { data: paths, error: null };
        },
      }),
    },
  };
  return { state, admin };
}

const call = (token?: string, method = "POST") =>
  new Request("https://example.test", {
    method,
    headers: token ? { Authorization: `Bearer ${token}` } : {},
    body: method === "POST" ? JSON.stringify({ user_id: "ben" }) : undefined, // must be ignored
  });

test("deletes the caller's photos and account, and nobody else's", async () => {
  const many = Array.from({ length: 1005 }, (_, i) => `ana/v${i}/shelf-1.jpg`); // more than one page
  const { state, admin } = fake([...many, "ana/v1/bill-2.jpg", "ben/v1/shelf-1.jpg"]);
  assert.equal((await handle(call("ana-token"), admin)).status, 200);
  assert.deepEqual([...state.files], ["ben/v1/shelf-1.jpg"]);
  assert.deepEqual(state.deleted, ["ana"]);
});

test("refuses a missing or wrong token", async () => {
  const { state, admin } = fake(["ana/v1/shelf-1.jpg"]);
  assert.equal((await handle(call(), admin)).status, 401);
  assert.equal((await handle(call("made-up"), admin)).status, 401);
  assert.equal((await handle(call("ana-token", "GET"), admin)).status, 405);
  assert.equal(state.files.size, 1);
  assert.deepEqual(state.deleted, []);
});

test("keeps the account if the photos can't be deleted, so it can be retried", async (t) => {
  t.mock.method(console, "error", () => {});
  const { state, admin } = fake(["ana/v1/shelf-1.jpg"], { failRemove: true });
  assert.equal((await handle(call("ana-token"), admin)).status, 500);
  assert.deepEqual(state.deleted, []);
});

test("a retry after a lost reply counts as deleted", async () => {
  const { admin } = fake([], { gone: true });
  assert.equal((await handle(call("ana-token"), admin)).status, 200);
});
