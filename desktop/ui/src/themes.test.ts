import { test } from "node:test";
import assert from "node:assert/strict";
import { themeVars, THEME_IDS } from "./themes.ts";

test("offers the same six themes as the phone", () => {
  assert.deepEqual(THEME_IDS, ["orbit", "night", "light", "nebula", "aurora", "solar"]);
});

test("a theme without accent uses its own accent", () => {
  const v = themeVars({ id: "orbit" });
  assert.equal(v.vars["--bg"], "#070a1a");
  assert.equal(v.vars["--accent"], "#7cf0ff");
  assert.equal(v.scheme, "dark");
});

test("the chosen accent replaces the theme's", () => {
  const v = themeVars({ id: "nebula", accent: "#FF7AC6" });
  assert.equal(v.vars["--accent"], "#ff7ac6");
  assert.equal(v.vars["--bg"], "#0e0718");
});

test("the light theme is a light color scheme", () => {
  assert.equal(themeVars({ id: "light" }).scheme, "light");
});

test("an unknown theme or a malformed accent falls back safely", () => {
  const v = themeVars({ id: "disco", accent: "red; background: url(x)" });
  assert.equal(v.vars["--bg"], "#070a1a");
  assert.equal(v.vars["--accent"], "#7cf0ff");
});

test("every theme defines the same variables", () => {
  const keys = Object.keys(themeVars({ id: "orbit" }).vars).sort();
  for (const id of THEME_IDS) {
    assert.deepEqual(Object.keys(themeVars({ id }).vars).sort(), keys, id);
  }
});
