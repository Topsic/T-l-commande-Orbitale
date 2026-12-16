# Itération 2 (v2.0.0) — conception

Approuvée par Topsic le 2026-12-16 (« ok »).

## Pourquoi

La v1.1 fonctionne bien, mais le curseur avance parfois par à-coups, l'appli
n'a qu'un seul look, elle se manie mal d'une seule main et ne sert pas à
jouer. L'itération 2 règle ces quatre points.

## Objectifs

1. **Curseur fluide.** Plus de saccades ni de retard visibles sur un Wi-Fi
   domestique normal.
2. **Thèmes.** 6 thèmes tout faits et une couleur d'accent au choix ; la
   fenêtre du PC prend le thème du téléphone connecté.
3. **Une main.** Une barre de clics et de défilement sous le pouce, une
   rangée de raccourcis choisis par l'utilisateur, un réglage gaucher /
   droitier.
4. **Manette.** Un écran manette en paysage ; le PC le présente aux jeux
   comme une vraie manette Xbox 360.

## Hors périmètre

- Personnalisation couleur par couleur, profils de disposition.
- Retour de vibration envoyé par les jeux à la manette.
- Installation automatique du pilote ViGEmBus (pilote système : c'est
  l'utilisateur qui l'installe).
- Fenêtre du PC en anglais.

## Anti-objectifs

- Le mode une main ne doit pas retirer les gestes à deux doigts.
- Un téléphone en v2 face à un PC en v1 ne doit pas échouer en silence.
- Pas de saccades nouvelles dues au lissage : il ajoute au plus ~10 ms.

## Approches retenues

| Sujet | Retenu | Écarté |
|---|---|---|
| Saccades | `TCP_NODELAY` des deux côtés + verrou Wi-Fi basse latence pendant la session (Android) + lissage léger côté PC | Passer en UDP : refonte du transport et du chiffrement, trop lourd pour le gain |
| Thèmes PC | Le téléphone envoie `theme` après l'authentification et à chaque changement ; le PC le garde | Un sélecteur séparé sur le PC : deux réglages à tenir en phase |
| Manette | ViGEmBus via la crate `vigem-client` (Xbox 360) | Touches clavier : beaucoup de jeux veulent une manette |

## Comportement

### Curseur
- Le PC active `TCP_NODELAY` sur chaque connexion acceptée ; le téléphone
  l'active sur son socket.
- Android : un `WifiLock` en mode basse latence (API 29+, sinon haute
  performance) est pris quand la session démarre et rendu à sa fin.
  Permission `WAKE_LOCK` (normale, pas de demande à l'utilisateur).
- PC : un « régulateur » reçoit les déplacements et les émet par pas de
  4 ms : à chaque pas il applique la moitié du reste, et tout le reste sous
  1 px. Un paquet arrivé groupé est ainsi étalé sur ~10 ms au lieu de
  sauter d'un coup.

### Thèmes
- Thèmes : **Orbite** (actuel), **Nuit** (noir AMOLED), **Clair**,
  **Nébuleuse** (violet), **Aurore** (vert), **Solaire** (ambre).
- Accent : la couleur du thème, ou une de 8 pastilles.
- Réglages → nouvelle section « Apparence ». Choix gardé sur le téléphone.
- Message `theme` `{id, accent}` (accent `#rrggbb` ou absent). Le PC le
  mémorise dans sa config et recolore la fenêtre tout de suite.

### Une main
- Réglages → « Mode une main » (désactivé par défaut) et « Main utilisée »
  (droite par défaut).
- Écran télécommande, mode activé : sous le pavé, une rangée de raccourcis
  qui défile horizontalement, puis une barre : clic gauche, clic droit,
  bande de défilement verticale. Main gauche : barre en miroir.
- Le bouton clic gauche maintenu = bouton enfoncé (glisser-déposer).
- Raccourcis au choix (6 par défaut, ordre libre) : copier, coller,
  couper, annuler, rétablir, tout sélectionner, Alt+Tab, bureau, capture
  d'écran, volume −, volume +, muet, lecture/pause, piste suivante, piste
  précédente, Échap, Entrée, retour arrière.
- Nouvelles touches du protocole : `volumeUp`, `volumeDown`, `volumeMute`,
  `playPause`, `nextTrack`, `prevTrack`, `printScreen`, `home`, `end`,
  `pageUp`, `pageDown`.

### Manette
- Bouton « Manette » dans la barre de la télécommande ; l'écran passe en
  paysage plein écran, retour par le bouton retour.
- Commandes : 2 sticks, croix, A B X Y, LB RB, LT RT (appui = 1), Start,
  Back. Plusieurs doigts en même temps. Vibration courte à l'appui si le
  retour haptique est activé.
- Message `pad` `{b, lx, ly, rx, ry, lt, rt}` envoyé à chaque changement,
  au plus 60 fois par seconde ; `padEnd` en quittant l'écran.
- PC : la première trame `pad` branche une manette Xbox 360 virtuelle ;
  `padEnd` ou la fin de session la débranche.
- Pilote absent : le PC répond `padStatus {state: "no_driver"}` ; le
  téléphone affiche « Installez ViGEmBus sur le PC » et la fenêtre du PC
  affiche un bandeau avec le lien.

### Version du protocole
- Le téléphone annonce `proto: 2`. Le PC v2 accepte 1 et 2.
- Un PC v1 répond `proto_mismatch` à un téléphone v2 : le téléphone dit
  de mettre à jour l'appli PC (message existant, texte précisé).

## Laissé au constructeur

Couleurs exactes des thèmes, dessin des sticks et des boutons, icônes,
taille de la barre une main (≥ 56 dp de haut).
