# Protocole Télécommande Orbitale — v2

Ce document fait foi pour l'appli PC (`desktop/`) et l'app mobile (`mobile/`).
Les exemples de référence sont dans `protocol/fixtures/` et sont vérifiés par
les deux suites de tests.

**Versions.** Le téléphone envoie `proto` 3 depuis la 3.0. Le PC accepte 1 à
3. Un téléphone plus ancien continue de fonctionner, sans les messages marqués
d'une version plus récente que la sienne. Toute autre valeur est refusée
(`proto_mismatch`). L'URI du
QR code garde sa propre version, `v=1`, car son format n'a pas changé.

## 1. Transport

- WebSocket sécurisé (`wss://<ip>:<port>/`), TLS 1.3 uniquement.
- Le PC présente un certificat auto-signé. Le téléphone **n'accepte que** le
  certificat dont l'empreinte SHA-256 (sur le DER, en hex minuscule, 64
  caractères) figure dans le QR code.
- Une trame texte = un message JSON. Taille maximale d'une trame : 16 Kio.
- Port par défaut 47800 ; si occupé, le PC essaie 47801 à 47810.
- Le PC refuse les connexions dont l'adresse source n'est pas dans
  10.0.0.0/8, 172.16.0.0/12, 192.168.0.0/16, 169.254.0.0/16 ou 127.0.0.0/8.

## 2. URI d'appairage (contenu du QR code)

```
orbitale://pair?v=1&h=192.168.1.20,10.0.0.5&p=47800&t=<jeton>&f=<empreinte>&n=<nom>
```

| Paramètre | Obligatoire | Règle |
|---|---|---|
| `v` | oui | Version du format de l'URI, `1` |
| `h` | oui | Une ou plusieurs IPv4 **privées** séparées par des virgules, la préférée d'abord |
| `p` | oui | Port, 1 à 65535 |
| `t` | oui | Jeton d'appairage : 16 octets aléatoires en base64url sans padding (22 caractères) |
| `f` | oui | Empreinte SHA-256 du certificat, 64 caractères hex minuscules |
| `n` | oui | Nom du PC, encodé URL (UTF-8) |

Le jeton est à usage unique et expire 300 secondes après sa création.

## 3. Déroulement

```
Téléphone                                  PC
   │──── TLS (empreinte vérifiée) ──────────►│
   │──── pair  {token, device} ─────────────►│  (ou hello {deviceId, deviceKey})
   │◄─── paired {deviceKey, pc} ─────────────│  (ou welcome / error)
   │──── m / b / s / txt / k ...  ──────────►│
   │◄──► ping / pong (toutes les 5 s) ──────►│
```

- Le premier message doit arriver dans les **5 s**, sinon le PC ferme.
- Sans trafic pendant **15 s**, chaque côté considère la connexion perdue.
- Un seul téléphone contrôle le PC : un nouvel appareil authentifié remplace
  l'ancien, dont la connexion est fermée.
- En cas d'`error`, le PC ferme la connexion juste après l'avoir envoyée.
- À la fin d'une session, le PC relâche tous les boutons et touches encore
  enfoncés.

## 4. Messages

Chaque message est un objet JSON avec un champ `t` (type). Les champs
inconnus sont ignorés ; un champ obligatoire manquant ou une valeur hors
limites rend le message invalide.

### Téléphone → PC

| `t` | Champs | Rôle |
|---|---|---|
| `pair` | `token` (string), `device` `{id, name}`, `proto` (1 ou 2) | Premier appairage |
| `hello` | `deviceId`, `deviceKey`, `proto` (1 ou 2) | Reconnexion d'un appareil connu |
| `m` | `dx`, `dy` (nombres, finis, \|v\| ≤ 1000) | Déplacement relatif du pointeur, en pixels |
| `b` | `btn` (`left` `right` `middle`), `a` (`click` `down` `up`) | Bouton de souris |
| `s` | `dx`, `dy` (mêmes limites que `m`) | Défilement (crans ; `dy` > 0 = vers le bas) |
| `txt` | `v` (string, 1 à 1024 caractères) | Texte Unicode à taper |
| `k` | `key`, `mods` (liste, optionnelle), `a` (`press` `down` `up`) | Touche |
| `theme` | `id` (1 à 32 lettres minuscules), `accent` (optionnel, `#rrggbb`) | v2. Thème choisi sur le téléphone ; la fenêtre du PC le reprend. Envoyé après `paired`/`welcome` puis à chaque changement |
| `pad` | `b`, `lx`, `ly`, `rx`, `ry`, `lt`, `rt` | v2. État complet de la manette, à chaque changement, au plus 60 fois par seconde. La première trame branche une manette Xbox 360 virtuelle |
| `padEnd` | — | v2. Le téléphone quitte l'écran manette ; le PC la débranche |
| `ping` / `pong` | — | Maintien de la connexion |

Identifiants de thème connus : `orbit`, `night`, `light`, `nebula`, `aurora`,
`solar`. Le PC affiche `orbit` pour un identifiant qu'il ne connaît pas. Sans
`accent`, c'est la couleur du thème ; sinon c'est la couleur déjà ajustée par
le téléphone pour rester lisible sur le fond du thème.

Manette (`pad`) :
- `b` : boutons enfoncés, bits XInput — haut `0x0001`, bas `0x0002`,
  gauche `0x0004`, droite `0x0008`, Start `0x0010`, Back `0x0020`, clic
  stick gauche `0x0040`, clic stick droit `0x0080`, LB `0x0100`, RB
  `0x0200`, Guide `0x0400`, A `0x1000`, B `0x2000`, X `0x4000`, Y `0x8000`.
  Le bit `0x0800` est refusé.
- `lx`, `ly`, `rx`, `ry` : sticks, de -1 à 1 ; droite et **haut** positifs.
- `lt`, `rt` : gâchettes, de 0 à 1.
- La manette est aussi débranchée à la fin de la session.

### PC → Téléphone

| `t` | Champs | Rôle |
|---|---|---|
| `paired` | `deviceKey` (43 caractères base64url), `pc` `{id, name}` | Appairage réussi |
| `welcome` | — | Reconnexion acceptée |
| `error` | `code` | Refus (voir §6), suivi de la fermeture |
| `padStatus` | `state` : `no_driver` (pilote ViGEmBus absent) ou `failed` | v2. La manette n'a pas pu être branchée. Envoyé une fois ; le PC ne réessaie qu'après un `padEnd` |
| `rumble` | `l`, `r` (nombres de 0 à 1) | v3, seulement aux sessions en `proto` 3 ou plus. Un jeu fait vibrer la manette : gros moteur `l`, petit moteur `r`. Envoyé à chaque changement, et `{0, 0}` au débranchement si la manette vibrait |
| `ping` / `pong` | — | Maintien de la connexion |

## 5. Touches

`key` vaut soit un nom, soit **un seul caractère** (par exemple `"c"` ou `"é"`).

Noms : `escape`, `tab`, `enter`, `backspace`, `delete`, `up`, `down`, `left`,
`right`, `space`.

Ajoutés en v2 (un PC en 1.x les refuse comme message invalide) : `volumeUp`,
`volumeDown`, `volumeMute`, `playPause`, `nextTrack`, `prevTrack`,
`printScreen`, `home`, `end`, `pageUp`, `pageDown`.

Ajoutés en v3 : `f1` à `f12` (sans zéro devant ; `f13` est refusé).

Modificateurs (`mods`) : `ctrl`, `alt`, `shift`, `meta` (touche Windows).

`a: "press"` avec des modificateurs : le PC enfonce les modificateurs dans
l'ordre, appuie et relâche la touche, puis relâche les modificateurs dans
l'ordre inverse.

## 6. Codes d'erreur

| Code | Signification |
|---|---|
| `bad_token` | Jeton ou clé d'appareil inconnus ou déjà utilisés |
| `expired` | Jeton d'appairage expiré |
| `revoked` | Appareil révoqué sur le PC |
| `proto_mismatch` | Version du protocole non prise en charge |
| `busy` | Le PC ne peut pas accepter de session pour le moment |
| `rate_limited` | Plus de 5 échecs d'authentification en 60 s depuis cette IP |
| `invalid_message` | Premier message invalide ou inattendu |

## 7. Sécurité

- La clé d'appareil (32 octets aléatoires, base64url) n'est stockée côté PC que
  sous forme de hachage SHA-256.
- Le téléphone garde la clé et l'empreinte du PC dans le stockage sécurisé du
  système (Keystore Android / Keychain iOS).
- Aucune donnée ne quitte le réseau local.
