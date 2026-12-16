import assert from "node:assert/strict";
import { mkdtempSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { test } from "node:test";
import { createMatch } from "./rules.ts";
import { guestHash, openResults } from "./results.ts";

test("results survive reopening, finalize only once, and belong to the participating guests", t => {
  const dir = mkdtempSync(join(tmpdir(), "night-shift-results-"));
  const path = join(dir, "results.sqlite");
  t.after(() => rmSync(dir, { recursive: true }));
  const a = guestHash("a".repeat(64))!;
  const b = guestHash("b".repeat(64))!;
  const others = ["c", "d", "e", "f", "0"].map(digit => guestHash(digit.repeat(64))!);
  assert.equal(guestHash("123456"), null);
  const store = openResults(path, 100);
  store.start("completed", [a, b, ...others], 200);
  store.start("unfinished", [a, b], 201);
  assert.deepEqual(store.history(a), []);

  const match = createMatch("completed", 0);
  match.result = "extracted";
  match.tick = 3200;
  store.finish(match, 300);
  match.result = "defenders_lost";
  store.finish(match, 400);
  store.close();

  const reopened = openResults(path, 500);
  t.after(() => reopened.close());
  const expected = [
    { id: "unfinished", outcome: "interrupted", finished_at: 500, final_tick: null },
    { id: "completed", outcome: "extracted", finished_at: 300, final_tick: 3200 },
  ];
  assert.deepEqual(reopened.history(a).map(row => ({ ...row })), expected);
  assert.deepEqual(reopened.history(b).map(row => ({ ...row })), expected);
  for (const guest of others) assert.deepEqual(reopened.history(guest).map(row => ({ ...row })), [expected[1]]);
  assert.deepEqual(reopened.history(guestHash("1".repeat(64))!), []);
});
