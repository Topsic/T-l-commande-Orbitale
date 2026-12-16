# Changelog

Toutes les évolutions notables de ce projet sont documentées ici.

Le format suit [Keep a Changelog](https://keepachangelog.com/fr/1.1.0/) et le
projet respecte le [versionnage sémantique](https://semver.org/lang/fr/).

## [Unreleased]

## [1.1.0] - 2026-12-16

### Changed
- **Appli téléphone** : palette sombre propre à l'appli au lieu des couleurs
  Material par défaut ; accueil avec la date de dernière connexion de chaque
  PC et un écran vide qui explique quoi faire ; cadre de visée dans le
  scanner ; nom du PC et point « connecté » dans la télécommande ; un cercle
  suit chaque doigt sur le pavé tactile ; réglages groupés.
- **Fenêtre du PC** : mise en page épurée autour du QR code, état du
  téléphone en clair, compte à rebours qui passe en ambre dans la dernière
  minute, révocation confirmée sur place, interrupteur natif pour le
  démarrage automatique.

### Fixed
- Une fois le QR code expiré, la fenêtre du PC relançait chaque seconde le
  chargement du code, de la liste des téléphones et la vérification du
  pare-feu. Elle demande maintenant un seul nouveau code (#29).
- Toucher un PC connu pendant une connexion en cours en relançait une autre.

## [1.0.0] - 2026-12-16

Première version : le téléphone devient souris et clavier du PC, sur le même Wi-Fi.

### Added
- **Connexion en un scan** : le PC affiche un QR code (adresses locales, port,
  jeton à usage unique valable 5 minutes, empreinte du certificat). Le
  téléphone le scanne, s'appaire, puis se reconnecte tout seul aux PC connus.
- **Sécurité** : WebSocket chiffré (TLS 1.3) avec certificat épinglé, clé
  d'appareil stockée hachée sur le PC, limite de 5 échecs par minute et par
  adresse, connexions acceptées seulement depuis le réseau local.
- **Pavé tactile** : déplacement avec accélération, clic, clic droit à deux
  doigts, défilement à deux doigts (sens naturel en option), glisser-déposer
  par double appui, retour haptique.
- **Clavier** : texte avec accents et emoji, modificateurs collants Ctrl, Alt,
  Maj et Win, touches Échap, Tab, Entrée, retour arrière, Suppr et flèches.
- **Appli PC (Windows)** : QR et état de connexion, liste des téléphones
  appairés avec révocation, icône dans la zone de notification, notification
  à l'appairage, lancement au démarrage en option, alerte si la règle de
  pare-feu manque.
- **Installeur Windows** : crée la règle de pare-feu (réseaux privés, TCP
  47800-47810) et la retire à la désinstallation.
- **Appli téléphone** : français et anglais, réglages (sensibilité, défilement
  naturel, retour haptique, langue), écran À propos, écran gardé allumé
  pendant la télécommande.
- **Publication** : politique de confidentialité, fiche des stores, manifeste
  de confidentialité iOS, signature Android release, icônes et écran de
  démarrage.
- Protocole v1 documenté (`docs/protocol.md`) avec fixtures partagées entre
  le PC et le téléphone.

### Security
- Une touche dont l'injection échoue ne laisse plus Ctrl, Alt, Maj ou Win
  enfoncé (#24).

[Unreleased]: https://github.com/Topsic/T-l-commande-Orbitale/compare/v1.0.0...HEAD
[1.0.0]: https://github.com/Topsic/T-l-commande-Orbitale/releases/tag/v1.0.0
