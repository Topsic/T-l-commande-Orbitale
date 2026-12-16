// Fenêtre principale : QR d'appairage et état de la connexion.
import { invoke } from "@tauri-apps/api/core";
import { listen } from "@tauri-apps/api/event";
import { ExpiryWatcher } from "./expiry.ts";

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
const autostart = $<HTMLInputElement>("#autostart");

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

function renderDevices(devices: DeviceView[]): void {
  noDevices.hidden = devices.length > 0;
  deviceList.replaceChildren(
    ...devices.map((d) => {
      const item = document.createElement("li");
      const info = document.createElement("div");
      const name = document.createElement("strong");
      name.textContent = d.name; // textContent : le nom vient du téléphone.
      const meta = document.createElement("span");
      meta.className = "muted";
      meta.textContent = d.connected
        ? "Connecté"
        : `Appairé le ${dateFormat.format(new Date(d.pairedAt * 1000))}`;
      if (d.connected) meta.classList.add("online");
      info.append(name, meta);
      const revoke = document.createElement("button");
      revoke.type = "button";
      revoke.className = "danger";
      revoke.textContent = "Révoquer";
      revoke.addEventListener("click", () => {
        if (!confirm(`Révoquer « ${d.name} » ? Il devra scanner un nouveau code.`)) return;
        void invoke<boolean>("revoke_device", { id: d.id }).then(loadDevices);
      });
      item.append(info, revoke);
      return item;
    }),
  );
}

async function loadDevices(): Promise<void> {
  try {
    renderDevices(await invoke<DeviceView[]>("list_devices"));
  } catch (err) {
    noDevices.hidden = false;
    noDevices.textContent = `Liste indisponible : ${String(err)}`;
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
      ? `${view.hosts.join(" · ")} — port ${view.port}`
      : "Aucun réseau local détecté : connectez ce PC au Wi-Fi.";
  expiry.setExpiry(view.expiresAt);
  tick();
}

async function load(command: "get_pairing" | "refresh_pairing"): Promise<void> {
  if (loading) return;
  loading = true;
  try {
    render(await invoke<PairingView>(command));
  } catch (err) {
    qr.textContent = `Impossible de générer le code : ${String(err)}`;
  } finally {
    loading = false;
  }
}

function tick(): void {
  const now = nowSeconds();
  const left = expiry.secondsLeft(now);
  const min = Math.floor(left / 60);
  const sec = String(left % 60).padStart(2, "0");
  countdown.textContent = `Code valable encore ${min}:${sec}`;
  expiry.tick(now);
}

refreshButton.addEventListener("click", () => void load("refresh_pairing"));
setInterval(tick, 1000);

void listen("pairing-changed", () => void load("get_pairing"));
void listen<DevicePayload>("device-connected", ({ payload }) => {
  status.textContent = `Connecté : ${payload.name ?? payload.deviceId}`;
  status.classList.add("online");
});
void listen<DevicePayload>("device-disconnected", () => {
  status.textContent = "Aucun téléphone connecté";
  status.classList.remove("online");
});

void listen("devices-changed", () => void loadDevices());

void load("get_pairing");
void loadDevices();
void loadSystem();
