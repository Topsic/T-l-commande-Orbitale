// Point d'entrée de la fenêtre. Le QR et la liste des appareils arrivent avec
// les branches feature/ws-server-pairing et feature/devices-management.
const pairing = document.querySelector<HTMLElement>("#pairing");
if (pairing) {
  pairing.innerHTML = '<p class="muted">Serveur bientôt disponible.</p>';
}
