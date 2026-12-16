// Fenêtre principale : QR d'appairage, téléphones appairés et réglages.
import { invoke } from "@tauri-apps/api/core";
import { listen } from "@tauri-apps/api/event";
import { ExpiryWatcher } from "./expiry.ts";
import { padBanner, type PadStatus } from "./pad.ts";
import { applyTheme, type ThemeChoice } from "./themes.ts";

interface PairingView {
  svg: string;
  uri: string;
  expiresAt: number;
  port: number;
  hosts: string[];
  pcName: string;
}

interface DeviceView {
  id: string;
  name: string;
  pairedAt: number;
  lastSeen: number | null;
  connected: boolean;
}

interface DevicePayload {
  deviceId: string;
  name: string | null;
}

const IDLE_STATUS = "Scannez ce code avec l'appli Orbitale sur votre téléphone.";
/** Délai pendant lequel « Révoquer » attend la confirmation. */
const CONFIRM_MS = 4000;

const $ = <T extends HTMLElement>(selector: string): T => {
  const el = document.querySelector<T>(selector);
  if (!el) throw new Error(`élément manquant : ${selector}`);
  return el;
};

const qr = $<HTMLDivElement>("#qr");
const pcName = $<HTMLElement>("#pc-name");
const address = $<HTMLElement>("#address");
const countdown = $<HTMLElement>("#countdown");
const status = $<HTMLElement>("#status");
const refreshButton = $<HTMLButtonElement>("#refresh");
const deviceList = $<HTMLUListElement>("#devices");
const noDevices = $<HTMLElement>("#no-devices");
const firewallBanner = $<HTMLElement>("#firewall");
const padBannerEl = $<HTMLElement>("#pad-banner");
const autostart = $<HTMLInputElement>("#autostart");

const emptyText = noDevices.textContent ?? "";

async function loadSystem(): Promise<void> {
  firewallBanner.hidden = await invoke<boolean>("firewall_rule_present").catch(() => true);
  autostart.checked = await invoke<boolean>("get_autostart").catch(() => false);
}

autostart.addEventListener("change", () => {
  const wanted = autostart.checked;
  invoke("set_autostart", { enabled: wanted }).catch(() => {
    autostart.checked = !wanted;
  });
});

const dateFormat = new Intl.DateTimeFormat("fr-FR", { dateStyle: "medium" });

function revokeButton(device: DeviceView): HTMLButtonElement {
  const button = document.createElement("button");
  button.type = "button";
  button.className = "revoke";
  button.textContent = "Révoquer";
  let timer = 0;
  const reset = (): void => {
    window.clearTimeout(timer);
    button.classList.remove("confirm");
    button.textContent = "Révoquer";
  };
  button.addEventListener("click", () => {
    if (!button.classList.contains("confirm")) {
      // Premier clic : on demande confirmation sur place, sans boîte modale.
      button.classList.add("confirm");
      button.textContent = "Confirmer ?";
      timer = window.setTimeout(reset, CONFIRM_MS);
      return;
    }
    reset();
    button.disabled = true;
    void invoke<boolean>("revoke_device", { id: device.id }).finally(loadDevices);
  });
  button.addEventListener("blur", reset);
  return button;
}

function renderDevices(devices: DeviceView[]): void {
  noDevices.hidden = devices.length > 0;
  noDevices.classList.remove("error");
  noDevices.textContent = emptyText;
  deviceList.replaceChildren(
    ...devices.map((d) => {
      const item = document.createElement("li");
      const who = document.createElement("div");
      who.className = "who";
      const name = document.createElement("span");
      name.className = "name";
      name.textContent = d.name; // textContent : le nom vient du téléphone.
      name.title = d.name;
      const meta = document.createElement("span");
      meta.className = d.connected ? "meta online" : "meta";
      meta.textContent = d.connected
        ? "Connecté en ce moment"
        : `Appairé le ${dateFormat.format(new Date(d.pairedAt * 1000))}`;
      who.append(name, meta);
      item.append(who, revokeButton(d));
      return item;
    }),
  );
}

async function loadDevices(): Promise<void> {
  try {
    renderDevices(await invoke<DeviceView[]>("list_devices"));
  } catch (err) {
    deviceList.replaceChildren();
    noDevices.hidden = false;
    noDevices.classList.add("error");
    noDevices.textContent = `Impossible de lire la liste : ${String(err)}`;
  }
}

let loading = false;
const expiry = new ExpiryWatcher(() => void load("refresh_pairing"));
const nowSeconds = (): number => Math.floor(Date.now() / 1000);

function render(view: PairingView): void {
  // Le SVG est produit localement par orbitale-core, jamais à partir d'une saisie.
  qr.innerHTML = view.svg;
  qr.title = view.uri;
  pcName.textContent = view.pcName;
  address.textContent =
    view.hosts.length > 0
      ? view.hosts.map((h) => `${h}:${view.port}`).join("  ·  ")
      : "Aucun réseau local détecté. Connectez ce PC au Wi-Fi.";
  expiry.setExpiry(view.expiresAt);
  tick();
}

async function load(command: "get_pairing" | "refresh_pairing"): Promise<void> {
  if (loading) return;
  loading = true;
  qr.classList.add("stale");
  refreshButton.disabled = true;
  try {
    render(await invoke<PairingView>(command));
  } catch (err) {
    const message = document.createElement("span");
    message.className = "qr-error";
    message.textContent = `Impossible de créer le code : ${String(err)}`;
    qr.replaceChildren(message);
  } finally {
    loading = false;
    qr.classList.remove("stale");
    refreshButton.disabled = false;
  }
}

function tick(): void {
  const now = nowSeconds();
  const left = expiry.secondsLeft(now);
  const min = Math.floor(left / 60);
  const sec = String(left % 60).padStart(2, "0");
  countdown.textContent = `Valable encore ${min}:${sec}`;
  countdown.classList.toggle("ending", left < 60);
  expiry.tick(now);
}

function showStatus(phone: string | null): void {
  status.textContent = phone === null ? IDLE_STATUS : `${phone} est connecté`;
  status.classList.toggle("online", phone !== null);
}

refreshButton.addEventListener("click", () => void load("refresh_pairing"));
setInterval(tick, 1000);

void listen("pairing-changed", () => void load("get_pairing"));
void listen<DevicePayload>("device-connected", ({ payload }) => {
  showStatus(payload.name ?? payload.deviceId);
});
void listen<DevicePayload>("device-disconnected", () => {
  showStatus(null);
  padBannerEl.hidden = true;
});
void listen("devices-changed", () => void loadDevices());
void listen<PadStatus>("pad-unavailable", ({ payload }) => {
  const banner = padBanner(payload);
  $<HTMLElement>("#pad-title").textContent = banner.title;
  $<HTMLElement>("#pad-detail").textContent = banner.detail;
  padBannerEl.hidden = false;
});
// Le téléphone choisit le thème ; le dernier reçu est gardé par le PC.
void listen<ThemeChoice>("theme-changed", ({ payload }) => applyTheme(payload));
invoke<ThemeChoice>("get_theme").then(applyTheme, () => {});

void load("get_pairing");
void loadDevices();
void loadSystem();
