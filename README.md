# Télécommande Orbitale

Transformez votre téléphone en souris et clavier pour contrôler votre PC à
distance, avec une connexion en un scan.

> Statut : en développement — version 1.0 en préparation.

## Comment ça marche

1. Lancez **Télécommande Orbitale** sur votre PC Windows : un QR code s'affiche.
2. Ouvrez l'app sur votre téléphone et scannez-le.
3. C'est tout : votre téléphone devient un pavé tactile et un clavier.

- **Souris** : glisser pour déplacer, toucher pour cliquer, deux doigts pour le
  clic droit et le défilement, toucher puis maintenir pour glisser-déposer.
- **Clavier** : texte avec accents et emoji, touches spéciales (Échap, Tab,
  Entrée, flèches…) et modificateurs Ctrl / Alt / Maj / Win.
- **Sécurisé** : connexion chiffrée (TLS 1.3) et épinglée par le QR code,
  réseau local uniquement, appareils révocables depuis le PC.
- **Privé** : aucune donnée collectée, aucun compte, aucun serveur tiers.

## Installation

### PC (Windows 10/11)
Téléchargez l'installeur depuis la page
[Releases](https://github.com/Topsic/T-l-commande-Orbitale/releases).

> L'installeur n'est pas encore signé : Windows SmartScreen peut afficher
> « Windows a protégé votre ordinateur ». Cliquez sur **Informations
> complémentaires** puis **Exécuter quand même**.

L'installeur autorise l'appli dans le pare-feu Windows pour les réseaux
**privés** uniquement. Votre Wi-Fi doit donc être déclaré comme réseau privé.

### Téléphone
Android et iOS (publication sur les stores à venir).

## Développement

| Dossier | Contenu |
|---|---|
| `desktop/` | Appli PC : Rust + Tauri v2 (`crates/orbitale-core` = logique testable) |
| `mobile/` | App Flutter (Android + iOS) |
| `protocol/fixtures/` | Exemples de messages partagés par les deux suites de tests |
| `docs/` | Conception, protocole, plan, politique de confidentialité |

Prérequis : Rust stable (MSVC), Node.js 20+, Flutter 3.50+, Android SDK.

```powershell
# PC
cargo test --manifest-path desktop/Cargo.toml
cd desktop; npm install; npm run tauri dev

# Mobile
cd mobile; flutter test; flutter run
```

Voir [CONTRIBUTING.md](CONTRIBUTING.md) pour le workflow Git et les
conventions, et [docs/protocol.md](docs/protocol.md) pour le protocole.

## Licence

[MIT](LICENSE)
