# Liste de contrôle d'une version

À suivre pour chaque version publiée (branche `release/x.y.z`).

## Avant la branche de release

- [ ] Toutes les issues du jalon sont fermées ; `develop` est vert en CI.
- [ ] `CHANGELOG.md` complété.

## Versions

- [ ] `desktop/Cargo.toml` (`workspace.package.version`), `desktop/src-tauri/tauri.conf.json` (`version`), `desktop/package.json`.
- [ ] `mobile/pubspec.yaml` : `version: x.y.z+N`, avec `N` strictement supérieur à la version précédente publiée sur les stores.

## Appli PC (Windows)

- [ ] `npm run tauri build` produit l'installeur NSIS.
- [ ] Installation sur un Windows propre : la règle de pare-feu « Télécommande Orbitale » (réseaux privés, TCP entrant 47800-47810) est créée, et retirée à la désinstallation.
- [ ] Appairage, pavé, clavier (« Été 2026 » dans le Bloc-notes), révocation, notification, lancement au démarrage.

## Appli téléphone

- [ ] `flutter test` et `flutter analyze` sans erreur.
- [ ] Android : `key.properties` présent (jamais commité), `flutter build appbundle --release` signé avec la clé d'upload.
- [ ] Manifeste fusionné vérifié : `aapt2 dump permissions app-release.apk` ne liste que les permissions justifiées dans `docs/store-listing.md`.
- [ ] iOS : archive Xcode signée ; `plutil -lint` sur `Info.plist` et `PrivacyInfo.xcprivacy`.
- [ ] Essai sur un vrai téléphone Android et un vrai iPhone : scan, reconnexion après mise en veille, perte du Wi-Fi (retour à l'accueil avec message), langue anglaise.

## Stores

- [ ] Politique de confidentialité en ligne : https://topsic.github.io/T-l-commande-Orbitale/privacy-policy
- [ ] Fiches, captures FR/EN et formulaires de confidentialité conformes à `docs/store-listing.md`.

## Publication

- [ ] PR `release/x.y.z` → `main`, tag `vx.y.z`, release GitHub avec l'installeur Windows.
- [ ] `main` refusionnée dans `develop`.
