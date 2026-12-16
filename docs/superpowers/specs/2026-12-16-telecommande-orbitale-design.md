# Télécommande Orbitale — Conception v1.0

- **Date** : 2026-12-16
- **Statut** : en attente de validation
- **Portée** : version 1.0 (pavé tactile, clics, défilement, clavier)

## 1. Intention

Transformer un téléphone en souris et clavier pour contrôler un PC à distance,
avec une connexion en **un seul scan** de QR code. L'utilisateur lance l'appli
sur son PC, ouvre l'app sur son téléphone, scanne le QR code affiché : le
téléphone devient immédiatement un pavé tactile et un clavier.

Le projet est mené comme par une équipe de développement : Git Flow, une Pull
Request par fonctionnalité, CI, revue, release taguée. L'app mobile doit
respecter les règles des stores pour pouvoir être publiée.

## 2. Objectifs, non-objectifs, anti-objectifs

### Objectifs (v1.0)
- Connexion en un scan, sans saisie d'adresse IP ni de code.
- **Souris** : glisser = déplacer, tap = clic gauche, tap à deux doigts = clic
  droit, glisser à deux doigts = défilement, double-tap maintenu = glisser-déposer.
- **Clavier** : saisie de texte via le clavier du téléphone (Unicode, accents
  compris) + barre de touches spéciales : Échap, Tab, Entrée, Retour arrière,
  Suppr, flèches, et modificateurs collants Ctrl / Alt / Maj / Win.
- Reconnexion automatique à un PC déjà appairé (sans rescanner).
- Interface mobile en français et en anglais.
- App mobile publiable sur Google Play et l'App Store.
- Appli PC pour Windows 10/11.

### Non-objectifs (v1.0)
- Contrôle via Internet (réseau local uniquement).
- Touches multimédia, raccourcis personnalisés, mode présentation (versions suivantes).
- Partage d'écran, transfert de fichiers.
- Paquets macOS / Linux (le code reste portable, mais seul Windows est testé et livré).
- Contrôle des fenêtres lancées en administrateur (limite Windows UIPI) — documenté.

### Anti-objectifs (échec même si « ça marche »)
- Frappes clavier lisibles en clair sur le Wi-Fi (mots de passe exposés).
- N'importe quel appareil du réseau peut prendre le contrôle du PC.
- Latence perceptible du curseur (objectif : < 30 ms de bout en bout sur un Wi-Fi correct).
- Collecte de données ou dépendance à un serveur tiers.

## 3. Contraintes

- **Mobile** : Flutter (choix de l'utilisateur), Android + iOS.
  Identifiant `com.topsic.orbitale`.
- **PC** : Rust + Tauri v2 (choix de l'utilisateur), Windows d'abord.
- **Réseau** : même réseau local uniquement.
- **Git** : Git Flow — `main` (releases), `develop` (intégration),
  `feature/*`, `docs/*`, `chore/*`, `release/*`. Une PR GitHub par branche vers
  `develop`. Messages au format Conventional Commits.
- **Machine de dev** : Windows. **iOS ne peut pas être compilé ni testé sans
  Mac** : la configuration iOS est préparée et vérifiée sur le papier, et le
  build iOS est fait par la CI GitHub Actions (runner macOS).

## 4. Approches envisagées

| Approche | Avantages | Inconvénients | Verdict |
|---|---|---|---|
| **A. WebSocket sécurisé (WSS) + certificat auto-signé épinglé via le QR** | Chiffré, standard, fiable (TCP), support natif en Rust et en Dart ; le QR transporte l'empreinte du certificat, donc pas d'autorité de certification nécessaire | TCP ajoute un peu de latence comparé à UDP | **Retenue** |
| B. WebSocket en clair (`ws://`) + jeton | Le plus simple | Frappes clavier lisibles sur le réseau (anti-objectif) ; trafic en clair déconseillé par Android et iOS | Écartée |
| C. UDP + chiffrement maison | Latence minimale | Pertes de paquets à gérer, crypto maison risquée, plus long | Écartée |

Langages et frameworks : imposés par l'utilisateur (Flutter, Rust + Tauri).

## 5. Architecture

```
┌──────────── PC Windows (Tauri) ────────────┐        ┌────── Téléphone (Flutter) ──────┐
│ Fenêtre (TS + Vite) : QR, appareils,       │        │ Scanner QR → Appairage          │
│ réglages                                   │        │ Pavé tactile + clavier          │
│        ▲ commandes Tauri                   │  WSS   │ Stockage sécurisé des clés      │
│ orbitale-core (Rust) :                     │◄──────►│ Client WSS (empreinte épinglée) │
│  serveur WSS · appairage · protocole       │  LAN   │                                 │
│  · injection d'entrées (enigo)             │        │                                 │
└────────────────────────────────────────────┘        └─────────────────────────────────┘
```

### Organisation du dépôt (monorepo)
```
desktop/                 Appli PC
  crates/orbitale-core/  Bibliothèque : protocole, appairage, serveur, entrées (testable sans interface)
  src-tauri/             Coquille Tauri v2 (barre des tâches, fenêtre, commandes)
  ui/                    Interface de la fenêtre (TypeScript + Vite, sans framework)
mobile/                  App Flutter
docs/                    Conception, protocole, confidentialité, guides
.github/                 CI, modèles de PR et d'issues
```

### Appli PC
- `orbitale-core` est séparé de Tauri pour être testé unitairement. L'injection
  d'entrées passe par un trait `InputBackend` : `EnigoBackend` en production et
  un `MockBackend` qui enregistre les appels pour les tests.
- Serveur : `tokio` + `tokio-tungstenite` + `rustls`. Le certificat
  auto-signé est généré au premier lancement avec `rcgen` et conservé dans le
  dossier de données de l'appli.
- QR code : crate `qrcode`, rendu en SVG dans la fenêtre.
- Icône dans la barre des tâches (afficher / quitter), démarrage avec Windows
  en option.
- Un seul téléphone contrôle le PC à la fois. Une nouvelle connexion approuvée
  remplace l'ancienne.

### App mobile
- Écrans : **Accueil** (PC connus + « Scanner »), **Scanner**, **Télécommande**
  (pavé tactile plein écran + bouton clavier + barre de touches spéciales),
  **Réglages** (sensibilité, défilement naturel, langue, retour haptique),
  **À propos / Confidentialité**.
- Paquets : `mobile_scanner` (QR), `flutter_secure_storage` (clés
  d'appareil), `flutter_riverpod` (état), `flutter_localizations` + fichiers
  ARB (FR/EN), `shared_preferences` (réglages). WebSocket via `dart:io` avec un
  `HttpClient` qui vérifie l'empreinte du certificat.
- Les déplacements sont accumulés et envoyés à 120 Hz au maximum, avec une
  accélération du pointeur réglable.

## 6. Protocole (v1)

### Contenu du QR code
```
orbitale://pair?v=1&h=192.168.1.20,10.0.0.5&p=47800&t=<jeton>&f=<sha256-cert>&n=<nom-du-PC>
```
- `h` : adresses IPv4 privées du PC (l'app essaie chacune).
- `p` : port (47800 par défaut ; le port suivant libre si celui-ci est pris).
- `t` : jeton d'appairage à usage unique, 128 bits aléatoires en base64url,
  valable 5 minutes, renouvelé après chaque appairage.
- `f` : empreinte SHA-256 du certificat. L'app refuse tout autre certificat.

### Messages (JSON sur WSS)
| Sens | Message | Rôle |
|---|---|---|
| T→PC | `{"t":"pair","token","device":{"id","name"},"proto":1}` | Premier appairage |
| PC→T | `{"t":"paired","deviceKey","pc":{"id","name"}}` | Clé d'appareil durable (256 bits), gardée dans le stockage sécurisé |
| T→PC | `{"t":"hello","deviceId","deviceKey","proto":1}` | Reconnexion |
| PC→T | `{"t":"welcome"}` / `{"t":"error","code"}` | `bad_token`, `expired`, `revoked`, `proto_mismatch`, `busy` |
| T→PC | `{"t":"m","dx","dy"}` | Déplacement relatif |
| T→PC | `{"t":"b","btn":"left\|right\|middle","a":"click\|down\|up"}` | Bouton |
| T→PC | `{"t":"s","dx","dy"}` | Défilement |
| T→PC | `{"t":"txt","v":"Été 2026"}` | Texte Unicode |
| T→PC | `{"t":"k","key":"enter","mods":["ctrl"],"a":"press\|down\|up"}` | Touche spéciale |
| ↔ | `{"t":"ping"}` / `{"t":"pong"}` | Maintien de la connexion (toutes les 5 s, coupure après 15 s) |

La spécification complète, avec la liste des touches et les codes d'erreur, se
trouve dans `docs/protocol.md`.

### Sécurité
- Le trafic est toujours chiffré (TLS 1.3, certificat épinglé).
- Le PC refuse les connexions qui ne viennent pas d'une adresse privée
  (RFC 1918 / link-local).
- Les clés d'appareil sont stockées hachées côté PC. La fenêtre PC liste les
  appareils et permet d'en révoquer un.
- Le premier appairage affiche une notification sur le PC.
- Quelques tentatives ratées par minute au maximum (limitation de débit).

## 7. Publication sur les stores

- **Android** : `targetSdk` = niveau exigé par Google Play au moment de la
  publication (API 36), `minSdk` 24. Permissions : `CAMERA`, `INTERNET`.
  Icône adaptative et écran de démarrage. Signature de release via un
  `key.properties` non versionné. Bundle AAB. Formulaire « Sécurité des
  données » : aucune donnée collectée.
- **iOS** : `NSCameraUsageDescription` et `NSLocalNetworkUsageDescription`
  (FR/EN), `PrivacyInfo.xcprivacy`, icônes, iOS 13 minimum.
- **Commun** : politique de confidentialité (`docs/privacy-policy.md`, prête à
  héberger sur GitHub Pages), licence MIT, numéros de version cohérents
  (`1.0.0+1`), app utilisable sans compte.

## 8. Tests et qualité

- **Rust** : tests unitaires du protocole (parsing, validation), de
  l'appairage (expiration, usage unique, révocation), de la traduction message
  → appels `InputBackend` (mock) ; tests d'intégration client ↔ serveur WSS en
  local. `cargo fmt`, `cargo clippy -D warnings`.
- **Flutter** : tests unitaires (analyse de l'URI du QR, sérialisation,
  accumulateur de déplacements), tests de widgets (gestes → messages),
  `flutter analyze`.
- **CI GitHub Actions** : Rust sur `windows-latest` ; Flutter sur
  `ubuntu-latest` (analyse, tests, build APK) ; build iOS sans signature sur
  `macos-latest`.
- **Test manuel de release** : checklist dans `docs/release-checklist.md`
  (appairage, souris, clavier avec accents, reconnexion, révocation).

## 9. Organisation du travail (simulation d'équipe)

Toutes les branches partent de `develop` et reviennent par PR :

1. `chore/project-setup` — README, CONTRIBUTING, licence MIT, `.gitignore`, `.editorconfig`, modèles de PR et d'issues
2. `docs/architecture` — ce document + `docs/protocol.md`
3. `feature/desktop-scaffold` — workspace Rust, Tauri v2, fenêtre vide, CI Rust
4. `feature/mobile-scaffold` — projet Flutter, thème, navigation, CI Flutter
5. `feature/core-protocol` — types des messages + validation + tests
6. `feature/ws-server-pairing` — certificat, serveur WSS, jetons, clés d'appareil, QR dans la fenêtre
7. `feature/input-injection` — trait `InputBackend`, enigo, souris et clavier
8. `feature/mobile-connection` — scanner, analyse de l'URI, client WSS épinglé, stockage sécurisé, reconnexion
9. `feature/touchpad` — gestes, accumulateur, réglages de sensibilité
10. `feature/keyboard` — saisie de texte, barre de touches, modificateurs collants
11. `feature/devices-management` — liste et révocation des appareils, notification d'appairage
12. `feature/i18n-fr-en` — traductions FR/EN
13. `chore/store-compliance` — icônes, écran de démarrage, permissions, manifeste de confidentialité, signature, politique de confidentialité
14. `release/1.0.0` — versions, CHANGELOG, fusion vers `main` + `develop`, tag `v1.0.0`

L'équipe est simulée par le processus (branches, PR avec description,
checklist de revue, issues et jalon `v1.0`). Les commits portent l'identité Git
de l'utilisateur ; aucune fausse identité n'est créée.

## 10. Décisions complémentaires (prises à la relecture)

- **Stockage PC** : appareils appairés (id, nom, hachage de clé, dates) dans
  `appareils.json`, réglages dans `reglages.json`, certificat et clé privée dans
  le dossier de données de l'appli (`%APPDATA%\com.topsic.orbitale`).
- **QR** : toujours affiché dans la fenêtre principale, avec un bouton
  « Nouveau code » et un renouvellement automatique à l'expiration.
- **Pare-feu Windows** : l'installeur ajoute une règle entrante limitée aux
  réseaux **privés** pour le port d'Orbitale. Si la règle manque, la fenêtre
  explique comment l'ajouter.
- **Installeur** : NSIS (bundle Tauri). Sans certificat de signature de code,
  Windows SmartScreen affichera un avertissement — documenté dans le README.
- **Politique de confidentialité** : les stores exigent une URL publique.
  Hébergement prévu sur GitHub Pages (nécessite un dépôt public ou un
  hébergement équivalent).

## 11. Laissé au développeur

- Courbe exacte d'accélération du pointeur et sensibilité par défaut.
- Mise en page détaillée et couleurs (thème sombre « orbital »).
- Choix fin des versions des crates et des paquets (dernières versions stables).
