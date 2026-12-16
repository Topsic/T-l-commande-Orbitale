// Thèmes de la fenêtre : les mêmes palettes que le téléphone
// (`mobile/lib/theme.dart`). Le téléphone choisit, le PC suit.

export const THEME_IDS = ["orbit", "night", "light", "nebula", "aurora", "solar"] as const;
export type ThemeId = (typeof THEME_IDS)[number];

export interface ThemeChoice {
  id: string;
  accent?: string | null;
}

interface Palette {
  scheme: "dark" | "light";
  bg: string;
  raised: string;
  raisedHigh: string;
  line: string;
  outline: string;
  text: string;
  muted: string;
  accent: string;
  planet: string;
  sun: string;
  danger: string;
}

const DARK_SUN = "#ffd36b";
const DARK_DANGER = "#ff7a8c";

const PALETTES: Record<ThemeId, Palette> = {
  orbit: {
    scheme: "dark", bg: "#070a1a", raised: "#0d1330", raisedHigh: "#131a3e",
    line: "#1c2550", outline: "#3a4578", text: "#e6eaff", muted: "#8f99c8",
    accent: "#7cf0ff", planet: "#4b6bff", sun: DARK_SUN, danger: DARK_DANGER,
  },
  night: {
    scheme: "dark", bg: "#000000", raised: "#0c0c10", raisedHigh: "#17171e",
    line: "#24242e", outline: "#3c3c4a", text: "#f2f2f5", muted: "#9c9cab",
    accent: "#9cc4ff", planet: "#5a6cff", sun: DARK_SUN, danger: DARK_DANGER,
  },
  light: {
    scheme: "light", bg: "#f5f6fa", raised: "#ffffff", raisedHigh: "#ebedf4",
    line: "#d9dde9", outline: "#a3aac2", text: "#12142a", muted: "#545a78",
    accent: "#2f4fe8", planet: "#2f4fe8", sun: "#8a5a0f", danger: "#c81e3a",
  },
  nebula: {
    scheme: "dark", bg: "#0e0718", raised: "#180e2a", raisedHigh: "#22153a",
    line: "#33224f", outline: "#55407a", text: "#f1e9ff", muted: "#ac9bcc",
    accent: "#c79bff", planet: "#8a4bff", sun: DARK_SUN, danger: DARK_DANGER,
  },
  aurora: {
    scheme: "dark", bg: "#04110e", raised: "#0a1d18", raisedHigh: "#102923",
    line: "#1b3b32", outline: "#305e50", text: "#e3fff5", muted: "#8fc2b1",
    accent: "#5ef2b5", planet: "#1fa77a", sun: DARK_SUN, danger: DARK_DANGER,
  },
  solar: {
    scheme: "dark", bg: "#140c04", raised: "#22150a", raisedHigh: "#2e1d0e",
    line: "#46301a", outline: "#6e4e2c", text: "#fff1de", muted: "#ccac8a",
    accent: "#ffc15e", planet: "#e0612f", sun: "#ffe29a", danger: DARK_DANGER,
  },
};

const HEX = /^#[0-9a-f]{6}$/i;

function isThemeId(id: string): id is ThemeId {
  return (THEME_IDS as readonly string[]).includes(id);
}

/**
 * Variables CSS d'un thème. Un thème inconnu donne « orbit » ; un accent
 * mal formé est ignoré (il arrive du réseau, il finit dans du CSS).
 */
export function themeVars(choice: ThemeChoice): {
  scheme: "dark" | "light";
  vars: Record<string, string>;
} {
  const p = PALETTES[isThemeId(choice.id) ? choice.id : "orbit"];
  const accent =
    choice.accent && HEX.test(choice.accent) ? choice.accent.toLowerCase() : p.accent;
  return {
    scheme: p.scheme,
    vars: {
      "--bg": p.bg,
      "--raised": p.raised,
      "--raised-high": p.raisedHigh,
      "--line": p.line,
      "--outline": p.outline,
      "--text": p.text,
      "--muted": p.muted,
      "--accent": accent,
      "--accent-deep": p.planet,
      "--sun": p.sun,
      "--danger": p.danger,
    },
  };
}

/** Applique un thème à la page. */
export function applyTheme(choice: ThemeChoice, root: HTMLElement = document.documentElement): void {
  const { scheme, vars } = themeVars(choice);
  for (const [name, value] of Object.entries(vars)) root.style.setProperty(name, value);
  root.style.colorScheme = scheme;
  root.dataset.theme = scheme;
}
