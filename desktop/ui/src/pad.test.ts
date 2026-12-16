import { test } from "node:test";
import assert from "node:assert/strict";
import { padBanner } from "./pad.ts";

test("a missing driver asks to install ViGEmBus", () => {
  const b = padBanner("no_driver");
  assert.match(b.title, /ViGEmBus/);
  assert.match(b.detail, /github\.com\/nefarius\/ViGEmBus/);
});

test("another failure suggests trying again", () => {
  const b = padBanner("failed");
  assert.doesNotMatch(b.title, /ViGEmBus/);
  assert.match(b.detail, /rouvrez/i);
});
