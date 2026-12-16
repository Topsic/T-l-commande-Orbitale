# Changelog

Toutes les évolutions notables de ce projet sont documentées ici.

Le format suit [Keep a Changelog](https://keepachangelog.com/fr/1.1.0/) et le
projet respecte le [versionnage sémantique](https://semver.org/lang/fr/).

## [Unreleased]

## [4.0.0] - 2026-12-17

### Added
- **Reconnexion en un geste** : le dernier PC utilisé ouvre l'accueil, avec
  un bouton « Reconnecter » ; le PC touché montre qu'il se connecte (#53).
- **Premier lancement guidé** : sans PC connu, l'accueil explique les trois
  étapes (installer l'appli sur le PC, même Wi-Fi, scanner le code) (#53).
- **Guide des gestes** : la première fois, le pavé présente ses quatre
  gestes ; « Compris » le ferme, et les réglages permettent de le revoir
  (#54).
- **Barre des modes sous le pouce** : Souris, Clavier et Manette sont en
  bas de l'écran de la télécommande, et non plus dans la barre du haut
  (#52).

### Changed
- **Finition Orbite** (#51) : polices embarquées (Onest pour le texte,
  Unbounded pour les titres) sur le téléphone et sur le PC, ciel étoilé
  discret sous le pavé, sur l'accueil et dans la fenêtre PC, point de
  contact en forme d'orbite, code QR posé dans son orbite.
- Le nom du PC s'affiche en entier dans la barre du haut (#52).
- Une fois un PC connu, « Scanner le QR code » passe au second plan derrière
  « Reconnecter ».
- Le texte d'aide affiché sur le pavé est remplacé par le guide des gestes.

## [3.0.0] - 2026-12-17

### Added
- **Raccourcis personnels** : créez vos propres raccourcis du mode une main,
  soit une combinaison (Ctrl, Alt, Maj, Win avec une lettre, un chiffre,
  F1 à F12 ou une touche nommée), soit un texte à taper. Jusqu'à 30 ; appui
  long pour les modifier ou les supprimer (#41).
- **Vibrations de la manette** : quand un jeu fait vibrer la manette, le
  téléphone vibre aussi, à la force du moteur le plus fort (#42).
- **Réglages de la manette** : zone morte des sticks (0 à 30 %, 10 % par
  défaut) et interrupteur des vibrations, dans une nouvelle section
  « Manette » (#43).
- **Touches F1 à F12** reconnues par le PC.

### Changed
- Protocole v3 (#44). Le PC accepte encore les téléphones en v2 ; ceux-ci
  ne reçoivent simplement pas les vibrations. Un PC resté en 2.x refuse un
  téléphone en 3.0 : mettez à jour les deux.
- Android : l'application demande la permission de vibrer.

## [2.0.0] - 2026-12-16

### Added
- **Thèmes** : six thèmes (Orbite, Nuit, Clair, Nébuleuse, Aurore, Solaire)
  et une couleur d'accent au choix, ajustée pour rester lisible. La fenêtre
  du PC prend le thème du téléphone (#34).
- **Mode une main** : une barre sous le pouce avec un clic gauche qui reste
  enfoncé pour glisser-déposer, un clic droit et une bande de défilement.
  Au-dessus, une rangée de raccourcis : 18 au choix, à cocher et ranger.
  Le mode gaucher met la barre en miroir (#35).
- **Manette Xbox** : le téléphone devient une manette Xbox 360 que Windows
  reconnaît, avec deux sticks, la croix, A B X Y, gâchettes, Start et Back,
  en paysage et en multitouch. Elle demande le pilote ViGEmBus sur le PC ;
  s'il manque, le téléphone et la fenêtre du PC le disent (#36).
- **Touches** : le PC reconnaît le volume, lecture/pause, les pistes,
  Impr. écran, Début/Fin et Page préc./suiv.

### Changed
- Protocole v2. Le PC accepte encore les téléphones en v1. Un PC resté en
  1.x refuse un téléphone en 2.0 : mettez à jour les deux.

### Fixed
- Le pointeur avançait par à-coups ou avec du retard : les mouvements sont
  maintenant lissés par tranches de 4 ms côté PC, l'algorithme de Nagle est
  coupé et, sur Android, le Wi-Fi reste en mode faible latence pendant la
  session (#33).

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

[Unreleased]: https://github.com/Topsic/T-l-commande-Orbitale/compare/v4.0.0...HEAD
[4.0.0]: https://github.com/Topsic/T-l-commande-Orbitale/compare/v3.0.0...v4.0.0
[3.0.0]: https://github.com/Topsic/T-l-commande-Orbitale/compare/v2.0.0...v3.0.0
[2.0.0]: https://github.com/Topsic/T-l-commande-Orbitale/compare/v1.1.0...v2.0.0
[1.1.0]: https://github.com/Topsic/T-l-commande-Orbitale/compare/v1.0.0...v1.1.0
[1.0.0]: https://github.com/Topsic/T-l-commande-Orbitale/releases/tag/v1.0.0
