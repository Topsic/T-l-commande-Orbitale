import { test } from "node:test";
import assert from "node:assert/strict";
import { ExpiryWatcher } from "./expiry.ts";

test("renews once when the code expires, not every tick", () => {
  let renewals = 0;
  const watcher = new ExpiryWatcher(() => renewals++);
  watcher.setExpiry(100);
  watcher.tick(99);
  assert.equal(renewals, 0);
  for (let now = 100; now < 110; now++) watcher.tick(now);
  assert.equal(renewals, 1);
});

test("renews again after a new code has expired", () => {
  let renewals = 0;
  const watcher = new ExpiryWatcher(() => renewals++);
  watcher.setExpiry(100);
  watcher.tick(100);
  watcher.setExpiry(400);
  watcher.tick(200);
  watcher.tick(400);
  watcher.tick(401);
  assert.equal(renewals, 2);
});

test("reports the time left, never negative", () => {
  const watcher = new ExpiryWatcher(() => {});
  assert.equal(watcher.secondsLeft(50), 0);
  watcher.setExpiry(100);
  assert.equal(watcher.secondsLeft(40), 60);
  assert.equal(watcher.secondsLeft(130), 0);
});
