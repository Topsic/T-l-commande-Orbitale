// Fenêtre principale : QR d'appairage et état de la connexion.
import { invoke } from "@tauri-apps/api/core";
import { listen } from "@tauri-apps/api/event";

interface PairingView {
  svg: string;
  uri: string;
  expiresAt: number;
  port: number;
  hosts: string[];
  pcName: string;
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

let expiresAt = 0;
let loading = false;

function render(view: PairingView): void {
  // Le SVG est produit localement par orbitale-core, jamais à partir d'une saisie.
  qr.innerHTML = view.svg;
  qr.title = view.uri;
  pcName.textContent = view.pcName;
  address.textContent =
    view.hosts.length > 0
      ? `${view.hosts.join(" · ")} — port ${view.port}`
      : "Aucun réseau local détecté : connectez ce PC au Wi-Fi.";
  expiresAt = view.expiresAt;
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
  const left = Math.max(0, expiresAt - Math.floor(Date.now() / 1000));
  const min = Math.floor(left / 60);
  const sec = String(left % 60).padStart(2, "0");
  countdown.textContent = `Code valable encore ${min}:${sec}`;
  if (left === 0 && expiresAt > 0) void load("get_pairing");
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

void load("get_pairing");
