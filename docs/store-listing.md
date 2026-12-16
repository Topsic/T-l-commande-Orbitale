# Fiche des stores

## Identité

| | Valeur |
|---|---|
| Identifiant | `com.topsic.orbitale` (Android `applicationId`, iOS bundle id) |
| Nom affiché sur le téléphone | Orbitale |
| Catégorie Play | Outils |
| Catégorie App Store | Utilitaires (secondaire : Productivité) |
| Classification | Tout public (PEGI 3 / 4+) : aucun contenu généré par d'autres, aucun achat |
| Politique de confidentialité | https://topsic.github.io/T-l-commande-Orbitale/privacy-policy |
| Contact | https://github.com/Topsic/T-l-commande-Orbitale/issues |

## Textes

### Français

**Titre** : Télécommande Orbitale

**Sous-titre / description courte (80 caractères max.)** : Votre téléphone devient souris et clavier pour votre PC, en un scan.

**Description longue** :

Contrôlez votre PC depuis votre canapé. Télécommande Orbitale transforme votre téléphone en pavé tactile et en clavier sans fil.

• Connexion en un scan : ouvrez l'appli sur votre PC, scannez le QR code, c'est prêt.
• Pavé tactile précis : déplacement avec accélération, clic, clic droit à deux doigts, défilement, glisser-déposer.
• Clavier complet : accents et emoji, Ctrl, Alt, Maj, Win, Échap, Tab, flèches.
• Privé par conception : tout reste sur votre Wi-Fi, connexion chiffrée, aucune donnée collectée, aucune publicité.
• Reconnexion automatique à vos PC connus.

Nécessite l'appli Télécommande Orbitale pour Windows (gratuite, open source) sur un PC connecté au même réseau Wi-Fi.

### English

**Title**: Orbital Remote

**Short description (80 characters max.)**: Turn your phone into a mouse and keyboard for your PC with a single scan.

**Full description**:

Control your PC from your couch. Orbital Remote turns your phone into a wireless touchpad and keyboard.

• One-scan connection: open the app on your PC, scan the QR code, done.
• Precise touchpad: pointer acceleration, click, two-finger right-click, scrolling, drag and drop.
• Full keyboard: accents and emoji, Ctrl, Alt, Shift, Win, Esc, Tab, arrows.
• Private by design: everything stays on your Wi-Fi, encrypted connection, no data collected, no ads.
• Automatic reconnection to your known PCs.

Requires the free, open source Orbital Remote app for Windows on a PC connected to the same Wi-Fi network.

## Permissions demandées (Android)

| Permission | Origine | Justification |
|---|---|---|
| `CAMERA` | app, `mobile_scanner` | Lire le QR code d'appairage. Facultative : `uses-feature camera required=false`. |
| `INTERNET` | app | Ouvrir la connexion WSS vers le PC sur le réseau local. |
| `WAKE_LOCK` | app, `wakelock_plus` | Permission « normale », sans demande à l'utilisateur : garder l'écran allumé et le Wi-Fi en mode basse latence pendant une session, pour que le curseur suive le doigt sans à-coups. Rendue à la fin de la session. |
| `ACCESS_NETWORK_STATE` | une dépendance (origine exacte : `build/app/outputs/logs/manifest-merger-release-report.txt`) | Permission « normale », sans demande à l'utilisateur : lire l'état de la connexion. Aucune donnée collectée. |
| `VIBRATE` | `vibration` | Permission « normale », sans demande à l'utilisateur : faire vibrer le téléphone quand un jeu fait vibrer la manette. Désactivable dans les réglages (« Vibrations de la manette »). |
| `com.topsic.orbitale.DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION` | AndroidX Core (si présente) | Permission interne à l'app, non visible par l'utilisateur : protège les récepteurs enregistrés dynamiquement. |

La CI (`Check merged permissions` dans `.github/workflows/mobile.yml`) échoue si le manifeste fusionné contient une permission absente de ce tableau.

## Google Play — formulaire « Sécurité des données »

- L'application collecte-t-elle ou partage-t-elle des types de données utilisateur obligatoires ? **Non.**
- Toutes les données sont-elles chiffrées en transit ? **Oui** (TLS 1.3 vers le PC, sur le réseau local).
- Les utilisateurs peuvent-ils demander la suppression des données ? Sans objet : aucune donnée n'est collectée ; les données locales s'effacent avec l'application.
- Publicité : **non**. Accès à la localisation : **non**.

## App Store — étiquettes de confidentialité

- **Données non collectées** (« Data Not Collected »).
- Suivi (App Tracking Transparency) : **aucun**.
- Manifeste de confidentialité : `mobile/ios/Runner/PrivacyInfo.xcprivacy` (aucun suivi, aucune donnée collectée, raison d'API `CA92.1` pour `UserDefaults`).
- Accès au réseau local : `NSLocalNetworkUsageDescription` affichée par iOS à la première connexion.

## Captures d'écran à fournir

Téléphone 6,7" et 5,5" (iOS), téléphone (Android) : accueil avec un PC connu, scanner, pavé tactile, panneau clavier, réglages. En français et en anglais.
