# Itération 3 (v3.0.0) : conception

Périmètre choisi par l'équipe le 2026-12-16. Topsic a autorisé l'itération 3 sans validation intermédiaire (« fait l'iteration 3 … je te donne toutes les permissions »). Le périmètre reprend sa liste d'envies : « tout customiser », « boutons personnalisables », « le transformer en manette et tout ».

## Pourquoi

La v2.0 a les thèmes, le mode une main avec 18 raccourcis tout faits, et une manette Xbox. Trois manques restent :
- les raccourcis sont imposés : impossible d'ajouter Ctrl+Maj+T ou une phrase qu'on tape souvent ;
- la manette est muette : les jeux qui font vibrer la manette ne font rien vibrer ;
- les sticks d'un écran tactile tremblent au repos, et rien ne se règle.

## Objectifs

1. **Raccourcis personnels.** L'utilisateur crée ses propres raccourcis. Chacun a un nom et fait l'une de deux choses :
   - une combinaison : Ctrl / Alt / Maj / Win, plus une touche ;
   - un texte à taper.
   Ils se rangent dans la même liste que les raccourcis tout faits.
2. **Vibrations de la manette.** Quand un jeu fait vibrer la manette Xbox virtuelle, le téléphone vibre, avec une intensité qui suit le jeu.
3. **Réglages de la manette.** Les réglages ont une section « Manette » avec deux choix :
   - la zone morte des sticks : 0 à 30 %, 10 % par défaut ;
   - les vibrations : activées par défaut.

## Hors périmètre

- Disposition libre des boutons de la manette, et profils de disposition.
- Macros, c'est-à-dire des suites de touches avec délais.
- Gyroscope.
- Fenêtre du PC en anglais.

## Anti-objectifs

- Un raccourci mal formé ne doit jamais partir au PC. Tout ce qui est enregistré passe la validation du protocole : texte de 1 à 1024 caractères, touche connue.
- La vibration ne doit pas continuer quand on quitte la manette, ni quand la connexion tombe.
- Les préférences de la v2 (liste de raccourcis) restent lues telles quelles.

## Approches retenues

| Sujet | Retenu | Écarté |
|---|---|---|
| Raccourcis | Réutiliser `k` (touche + modificateurs) et `txt`, sans changer le protocole. Stockage : JSON dans les préférences ; l'ordre reste la liste de chaînes de la v2, avec des ids `custom:<id>` | Un message « macro » : il faut un nouveau protocole pour un besoin qu'on n'a pas |
| Vibrations, PC | Fonction `unstable_xtarget_notification` de `vigem-client` : un fil par manette branchée reçoit les vibrations (gros moteur, petit moteur) et les relaie à la session | Lire XInput en boucle : ne voit pas la manette virtuelle |
| Vibrations, téléphone | Paquet `vibration` (Android : amplitude ; iOS : Core Haptics) | `HapticFeedback` : pas d'intensité ni de durée |
| Version | Protocole 3 : le PC n'envoie `rumble` qu'à un téléphone en v3. Un téléphone en v3 face à un PC 2.x reçoit `proto_mismatch`, déjà expliqué à l'écran : on met à jour les deux. D'où la v3.0.0 | Envoyer `rumble` à tous : un téléphone v2 rejette les messages inconnus |

## Comportement

### Raccourcis personnels
- Écran Raccourcis : un bouton « Nouveau raccourci » ouvre une feuille avec :
  - le nom (1 à 24 caractères) ;
  - le type, combinaison ou texte ;
  - pour une combinaison : des puces Ctrl / Alt / Maj / Win, plus une touche choisie dans une liste. La liste contient les lettres, les chiffres, F1 à F12, et les touches nommées du protocole.
  - pour un texte : un champ de 1 à 1024 caractères.
- Un raccourci personnel se modifie ou se supprime d'un appui long dans la liste.
- Un raccourci personnel créé est coché d'office et ajouté en fin de liste.
- Il s'affiche dans la rangée une main avec son nom et une icône : clavier pour une combinaison, texte pour un texte.
- Il envoie `k {key, mods, a: press}` ou `txt {v}`.
- Au plus 30 raccourcis personnels.

### Vibrations
- Le PC envoie `rumble {l, r}` : deux nombres de 0 à 1 (gros et petit moteur, valeur brute / 255).
  - Il l'envoie à chaque changement signalé par le pilote, seulement si la session parle le protocole 3 ou plus.
  - Il envoie `{0, 0}` en débranchant la manette.
- Téléphone, sur l'écran manette, quand les vibrations sont activées :
  - `max(l, r) > 0` : vibration continue d'intensité `max(l, r)`, renouvelée tant qu'aucun `{0,0}` n'arrive, mais coupée au plus tard 5 s après le dernier message ;
  - `0` : arrêt.
  - Quitter l'écran ou perdre la connexion arrête la vibration.

### Réglages de la manette
- Zone morte : en dessous de ce rayon, un stick vaut 0. Au-delà, la course est remise à l'échelle pour aller de 0 à 1 sans saut.
- Section « Manette » dans les réglages, après « Une main ».

## Protocole v3
- Le téléphone envoie `proto` 3. Le PC accepte de 1 à 3.
- Nouveau message serveur `rumble`, réservé aux sessions en protocole 3 ou plus.
- Nouvelles touches `f1` à `f12` pour `k`. Un PC 2.x les refuserait, mais il refuse déjà un téléphone en v3.
- Fixtures partagées et `docs/protocol.md` sont mis à jour.

## Laissé au constructeur
- La liste exacte des touches proposées, prise parmi les touches que le protocole connaît déjà.
- Le texte et la mise en page de la feuille d'édition, dans le style des réglages.
