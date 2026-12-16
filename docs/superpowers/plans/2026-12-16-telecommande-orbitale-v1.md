# Télécommande Orbitale v1.0 — Plan d'implémentation

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal :** livrer la v1.0 : une appli PC Windows (Rust + Tauri v2) et une app
mobile Flutter qui transforme le téléphone en pavé tactile et clavier, avec un
appairage en un scan de QR code, sur le réseau local, en WSS avec certificat
épinglé.

**Architecture :** monorepo. `desktop/crates/orbitale-core` contient toute la
logique PC testable (protocole, appairage, serveur WSS, injection d'entrées
derrière un trait). `desktop/src-tauri` est une coquille fine (fenêtre, barre
des tâches, commandes). `mobile/` est l'app Flutter, dont la logique (analyse
de l'URI, gestes, composition clavier) est en Dart pur et testable. Les deux
côtés valident le même contrat JSON grâce à des fixtures partagées dans
`protocol/fixtures/`.

**Tech Stack :**
- PC : Rust stable (MSVC), Tauri 2, tokio, tokio-tungstenite, tokio-rustls / rustls, rcgen, sha2, rand, base64, serde / serde_json, qrcode, local-ip-address, enigo 0.3+, thiserror, anyhow ; interface en TypeScript + Vite.
- Mobile : Flutter 3.50 / Dart 3.14, flutter_riverpod, mobile_scanner, flutter_secure_storage, shared_preferences, crypto, flutter_localizations / intl.

**Spec :** `docs/superpowers/specs/2026-12-16-telecommande-orbitale-design.md`

## Contraintes globales

- Identifiant d'app : `com.topsic.orbitale` (Android `applicationId`, iOS bundle id, Tauri `identifier`).
- Version : `1.0.0` (mobile `1.0.0+1`).
- Langues mobile : `fr` (par défaut) et `en`.
- Protocole : `proto = 1` ; URI `orbitale://pair?v=1&h=<ips séparées par des virgules>&p=<port>&t=<jeton>&f=<sha256 hex minuscule du DER>&n=<nom du PC encodé URL>`.
- Port : 47800 par défaut, repli sur 47801 à 47810.
- Jeton d'appairage : 16 octets aléatoires en base64url sans padding (22 caractères), usage unique, valable 300 s.
- Clé d'appareil : 32 octets aléatoires en base64url sans padding (43 caractères). Côté PC, on ne stocke que son hachage SHA-256 en hex.
- Keepalive : `ping` toutes les 5 s, coupure après 15 s sans trafic.
- Premier message : il doit arriver dans les 5 s suivant l'ouverture de la connexion, sinon fermeture.
- Limites : `txt.v` ≤ 1024 caractères ; `|dx|`, `|dy|` ≤ 1000 et finis ; trame WebSocket ≤ 16 Kio.
- Limitation de débit : 5 échecs d'authentification par minute et par IP, au-delà erreur `rate_limited`.
- Connexions acceptées uniquement depuis 10/8, 172.16/12, 192.168/16, 169.254/16 et 127/8 (tests).
- Un seul contrôleur actif : un nouvel appareil authentifié remplace l'ancien.
- Android : `minSdk 24`, `targetSdk 36`. iOS : 13.0 minimum.
- Licence : MIT. Messages de commit : Conventional Commits.

## Review Focus

1. **Déconnexion pendant un glisser ou avec un modificateur collant** → le PC relâche tous les boutons et toutes les touches qu'il tient (sinon, Ctrl ou le clic gauche restent bloqués). Testé dans Task 12 (`release_all_on_disconnect`).
2. **PC avec plusieurs interfaces (VPN, Hyper-V, Wi-Fi + Ethernet)** → le QR liste toutes les IPv4 privées, en commençant par 192.168.*, et l'app les essaie dans l'ordre avec 2 s de délai max chacune. Testé dans Task 9 (`private_ips_sorted`) et Task 16 (`tries_hosts_in_order`).
3. **Port 47800 déjà pris** → repli sur le suivant, et le QR affiche le port réellement utilisé. Testé dans Task 9 (`bind_falls_back_to_next_port`).
4. **Wi-Fi coupé ou app passée en arrière-plan** → le PC libère la place au bout de 15 s, et l'app se reconnecte au retour au premier plan. Testé dans Task 10 (`idle_session_times_out`) et Task 16 (`reconnects_on_resume`).
5. **Long collage ou emoji / accents** → l'app découpe le texte en morceaux de 1024 caractères au plus, sans couper un graphème ; le PC injecte de l'Unicode. Testé dans Task 20 (`chunks_long_text_on_grapheme_boundaries`).
6. **Messages malformés ou trop gros** → le PC les ignore ou ferme la session, sans jamais planter. Testé dans Task 6 (`rejects_out_of_range`) et Task 10 (`malformed_message_closes_session`).

## Conventions de branche (s'appliquent à chaque branche ci-dessous)

```bash
git checkout develop && git pull
git checkout -b <branche>
# ... tâches, un commit par étape « Commit » ...
git push -u origin <branche>
gh pr create --base develop --title "<titre>" --body-file <résumé + checklist de revue>
# après CI verte et revue : fusion sans squash (garde l'historique)
gh pr merge --merge --delete-branch
```

Commandes de test :
- PC : `cargo test --manifest-path desktop/Cargo.toml`
- Mobile : `cd mobile && flutter test`

---

## Branche `docs/architecture` (existe déjà, contient la spec)

### Task 1 : Spécification du protocole et fixtures partagées

**Files :**
- Create : `docs/protocol.md`
- Create : `protocol/fixtures/client_messages_valid.json`
- Create : `protocol/fixtures/client_messages_invalid.json`
- Create : `protocol/fixtures/server_messages.json`
- Create : `protocol/fixtures/pairing_uris.json`

**Interfaces :**
- Produces : fichiers JSON lus par les tests Rust (Task 6, Task 9) et Dart (Task 14). Format :
  - fichiers `*_messages*.json` : un tableau de `{ "name": string, "json": object }` ;
  - `pairing_uris.json` : `{ "valid": [{ "uri", "expected": {hosts, port, token, fingerprint, pcName} }], "invalid": [{ "uri", "reason" }] }`.

- [ ] **Step 1 : rédiger `docs/protocol.md`.** Y décrire l'URI, chaque message de la section 6 de la spec, la liste des touches (`escape tab enter backspace delete up down left right space` + un caractère unique), les modificateurs (`ctrl alt shift meta`), les codes d'erreur (`bad_token expired revoked proto_mismatch busy rate_limited invalid_message`), les délais et les limites des Contraintes globales.
- [ ] **Step 2 : écrire les fixtures.**
  - Valides : un exemple de chaque message, dont `{"t":"txt","v":"Été 2026 🚀"}` et `{"t":"k","key":"c","mods":["ctrl"],"a":"press"}`.
  - Invalides : `dx` égal à 1001, `txt` de 1025 caractères, `key` à `"enterr"`, `t` inconnu, champ manquant, `mods` à `["hyper"]`.
  - URI invalides : sans `t`, `p` à 70000, `f` de 63 caractères, `h` public (`8.8.8.8`), schéma `http`.
- [ ] **Step 3 : vérifier** que chaque fixture est du JSON valide : `node -e "for (const f of require('fs').readdirSync('protocol/fixtures')) JSON.parse(require('fs').readFileSync('protocol/fixtures/'+f))"`. Résultat attendu : aucune sortie, code 0.
- [ ] **Step 4 : commit** `docs(protocol): add protocol v1 specification and shared fixtures`, puis ouvrir la PR `docs/architecture` (spec + plan + protocole).

---

## Branche `chore/project-setup`

### Task 2 : Fondations du dépôt

**Files :**
- Modify : `README.md` (pitch, captures à venir, installation PC et mobile, avertissement SmartScreen, structure du dépôt)
- Create : `CONTRIBUTING.md` (Git Flow, nommage des branches, Conventional Commits, commandes de test, règles de PR)
- Create : `LICENSE` (MIT, 2026, Topsic)
- Create : `.gitignore` (Rust `target/`, Node `node_modules/` et `dist/`, Flutter `.dart_tool/` `build/` `.flutter-plugins*`, `mobile/android/key.properties`, `*.jks`, `*.keystore`, `.env`)
- Create : `.gitattributes` (`* text=auto eol=lf`, `*.bat eol=crlf`)
- Create : `.editorconfig`
- Create : `CHANGELOG.md` (format Keep a Changelog, section `[Unreleased]`)
- Create : `.github/pull_request_template.md` (résumé, type, checklist : tests, fmt/analyze, docs, captures)
- Create : `.github/ISSUE_TEMPLATE/bug_report.yml`, `.github/ISSUE_TEMPLATE/feature_request.yml`

- [ ] **Step 1 : créer les fichiers ci-dessus.**
- [ ] **Step 2 : vérifier** `git status`. Résultat attendu : seuls ces fichiers apparaissent, et aucun avertissement LF/CRLF au `git add`.
- [ ] **Step 3 : commit** — un commit par groupe : `docs: add README, CONTRIBUTING and MIT license`, `chore: add gitignore, gitattributes and editorconfig`, `chore(github): add PR and issue templates`.
- [ ] **Step 4 : créer sur GitHub le jalon `v1.0` et une issue par branche feature** (titres = noms de branches). Les PR suivantes les ferment avec `Closes #N`.

---

## Branche `feature/desktop-scaffold`

### Task 3 : Workspace Rust + coquille Tauri + CI PC

**Files :**
- Create : `desktop/Cargo.toml` (workspace : `crates/orbitale-core`, `src-tauri`)
- Create : `desktop/crates/orbitale-core/Cargo.toml`, `desktop/crates/orbitale-core/src/lib.rs`
- Create : `desktop/src-tauri/` (via `npm create tauri-app`, puis nettoyage) : `Cargo.toml`, `tauri.conf.json`, `build.rs`, `src/main.rs`, `capabilities/default.json`, `icons/`
- Create : `desktop/package.json`, `desktop/vite.config.ts`, `desktop/tsconfig.json`, `desktop/ui/index.html`, `desktop/ui/src/main.ts`, `desktop/ui/src/styles.css`
- Create : `.github/workflows/desktop.yml`

**Interfaces :**
- Produces : crate `orbitale_core` (lib) dont dépend `src-tauri` ; `tauri.conf.json` avec `identifier: "com.topsic.orbitale"`, `productName: "Télécommande Orbitale"`, `version: "1.0.0"`, bundle cible `nsis`.

- [ ] **Step 1 : écrire le test de fumée** `orbitale_core::version()` dans `crates/orbitale-core/src/lib.rs` : `assert_eq!(version(), env!("CARGO_PKG_VERSION"))`.
- [ ] **Step 2 : lancer** `cargo test --manifest-path desktop/Cargo.toml`. Résultat attendu : FAIL, `version` introuvable.
- [ ] **Step 3 : implémenter** `pub fn version() -> &'static str`.
- [ ] **Step 4 : lancer** `cargo test` (PASS) puis `cd desktop && npm install && npm run tauri dev`. Résultat attendu : une fenêtre « Télécommande Orbitale » s'ouvre.
- [ ] **Step 5 : écrire la CI `desktop.yml`** : sur `windows-latest`, pour les PR vers `develop` et `main` et les push. Étapes : checkout, toolchain stable avec rustfmt + clippy, cache, `cargo fmt --all --check`, `cargo clippy --all-targets -- -D warnings`, `cargo test`, `npm ci && npm run build`.
- [ ] **Step 6 : commit** `build(desktop): scaffold Rust workspace and Tauri v2 shell`, puis `ci(desktop): add Windows build, lint and test workflow`.

---

## Branche `feature/mobile-scaffold`

### Task 4 : Projet Flutter, thème, navigation, l10n, CI mobile

**Files :**
- Create : `mobile/` via `flutter create --org com.topsic --project-name orbitale --platforms android,ios mobile`
- Modify : `mobile/pubspec.yaml` (dépendances de la Tech Stack ; `flutter: generate: true` ; `version: 1.0.0+1`)
- Create : `mobile/l10n.yaml`, `mobile/lib/l10n/app_fr.arb`, `mobile/lib/l10n/app_en.arb`
- Create : `mobile/lib/main.dart`, `mobile/lib/app.dart`, `mobile/lib/theme.dart`
- Create : `mobile/lib/screens/home_screen.dart` (provisoire)
- Create : `mobile/analysis_options.yaml` (`flutter_lints` + `strict-casts`, `strict-raw-types`)
- Create : `mobile/test/app_test.dart`
- Create : `.github/workflows/mobile.yml`

**Interfaces :**
- Produces : `OrbitaleApp` (widget racine, `ProviderScope` au-dessus) ; routes nommées `/` (accueil), `/scan`, `/remote`, `/settings`, `/about` ; `AppLocalizations.of(context)` ; `orbitaleTheme()` (thème sombre).

- [ ] **Step 1 : écrire le test** `app_test.dart` : `pumpWidget(ProviderScope(child: OrbitaleApp(locale: Locale('fr'))))` affiche le texte de `homeTitle` (« Télécommande Orbitale »), et avec `Locale('en')` affiche « Orbital Remote ».
- [ ] **Step 2 : lancer** `flutter test`. Résultat attendu : FAIL.
- [ ] **Step 3 : implémenter** `OrbitaleApp({Locale? locale})`, les ARB (`homeTitle`, `scanButton`), le thème et la route `/`.
- [ ] **Step 4 : lancer** `flutter test` et `flutter analyze`. Résultat attendu : PASS, « No issues found ».
- [ ] **Step 5 : écrire la CI `mobile.yml`.**
  - Job `ubuntu-latest` : Flutter stable, `flutter pub get`, `flutter analyze`, `flutter test`, `flutter build apk --debug`.
  - Job `macos-latest` : `flutter build ios --no-codesign`.
- [ ] **Step 6 : commit** `build(mobile): scaffold Flutter app with theme, routing and l10n`, puis `ci(mobile): add analyze, test, Android and iOS build workflow`.

---

## Branche `feature/core-protocol`

### Task 5 : Noms de touches et modificateurs

**Files :**
- Create : `desktop/crates/orbitale-core/src/protocol/mod.rs`, `desktop/crates/orbitale-core/src/protocol/keys.rs`

**Interfaces :**
- Produces :
  - `pub enum KeyName { Escape, Tab, Enter, Backspace, Delete, Up, Down, Left, Right, Space, Char(char) }`, avec `impl FromStr` et `impl Display`, et serde via `#[serde(try_from = "String", into = "String")]` ;
  - `pub enum Modifier { Ctrl, Alt, Shift, Meta }` (serde en minuscules) ;
  - `pub enum MouseBtn { Left, Right, Middle }`, `pub enum BtnAction { Click, Down, Up }`, `pub enum KeyAction { Press, Down, Up }` (serde en minuscules).

- [ ] **Step 1 : tests.**
  - `"enter".parse::<KeyName>() == Ok(KeyName::Enter)` ;
  - `"c".parse() == Ok(KeyName::Char('c'))` ;
  - `"é".parse() == Ok(Char('é'))` ;
  - `"enterr".parse()` est une erreur ;
  - `"".parse()` est une erreur ;
  - aller-retour serde `KeyName::Char('c')` ↔ `"c"`.
- [ ] **Step 2 : lancer** `cargo test keys`. Résultat attendu : FAIL.
- [ ] **Step 3 : implémenter.** Une chaîne d'exactement un `char` donne `Char`, sinon le nom en minuscules.
- [ ] **Step 4 : lancer** `cargo test keys`. Résultat attendu : PASS.
- [ ] **Step 5 : commit** `feat(core): add key, modifier and button protocol types`.

### Task 6 : Messages client / serveur et validation

**Files :**
- Create : `desktop/crates/orbitale-core/src/protocol/messages.rs`
- Test : `desktop/crates/orbitale-core/tests/fixtures.rs`

**Interfaces :**
- Consumes : les types de Task 5.
- Produces :
  - `#[serde(tag = "t", rename_all = "lowercase", rename_all_fields = "camelCase")] pub enum ClientMsg { Pair { token: String, device: DeviceInfo, proto: u32 }, Hello { device_id: String, device_key: String, proto: u32 }, #[serde(rename="m")] Move { dx: f32, dy: f32 }, #[serde(rename="b")] Button { btn: MouseBtn, a: BtnAction }, #[serde(rename="s")] Scroll { dx: f32, dy: f32 }, Txt { v: String }, #[serde(rename="k")] Key { key: KeyName, #[serde(default)] mods: Vec<Modifier>, a: KeyAction }, Ping, Pong }` ;
  - `pub struct DeviceInfo { pub id: String, pub name: String }` ;
  - `pub enum ServerMsg { Paired { device_key: String, pc: PcInfo }, Welcome, Error { code: ErrorCode }, Ping, Pong }` (même attribut serde) ;
  - `pub struct PcInfo { pub id: String, pub name: String }` ;
  - `pub enum ErrorCode { BadToken, Expired, Revoked, ProtoMismatch, Busy, RateLimited, InvalidMessage }` (serde en snake_case) ;
  - `pub fn parse_client(text: &str) -> Result<ClientMsg, ProtocolError>`, qui désérialise puis appelle `validate()` ;
  - `pub const PROTO_VERSION: u32 = 1`.

- [ ] **Step 1 : tests** dans `tests/fixtures.rs`. Lire `../../../protocol/fixtures/*.json` avec `include_str!`.
  - `valid_client_messages_parse` : chaque fixture valide est acceptée par `parse_client`.
  - `invalid_client_messages_rejected` : chaque fixture invalide est refusée.
  - `server_messages_roundtrip` : `serde_json::to_value(from_value(x)) == x` pour chaque message serveur.
  - `rejects_out_of_range` : `parse_client(r#"{"t":"m","dx":NaN...}"#)` est refusé, ainsi que `dx = 1e9`.
- [ ] **Step 2 : lancer** `cargo test --test fixtures`. Résultat attendu : FAIL.
- [ ] **Step 3 : implémenter** les types, `parse_client` et `validate`, avec les limites des Contraintes globales.
- [ ] **Step 4 : lancer** `cargo test`. Résultat attendu : PASS.
- [ ] **Step 5 : commit** `feat(core): add protocol v1 messages with validation`, puis `test(core): validate protocol against shared fixtures`.

---

## Branche `feature/ws-server-pairing`

### Task 7 : Jetons d'appairage et magasin d'appareils

**Files :**
- Create : `desktop/crates/orbitale-core/src/pairing/mod.rs`, `pairing/token.rs`, `pairing/devices.rs`, `pairing/rate_limit.rs`

**Interfaces :**
- Produces :
  - `pub struct PairingManager` ;
  - `PairingManager::new(store: DeviceStore) -> Self` ;
  - `fn current_token(&mut self, now: u64) -> PairingToken`, qui renvoie le jeton existant ou en crée un s'il est expiré ou absent ;
  - `fn refresh_token(&mut self, now: u64) -> PairingToken` ;
  - `fn redeem(&mut self, token: &str, device: &DeviceInfo, now: u64) -> Result<String /*device_key*/, ErrorCode>` ;
  - `fn authenticate(&self, device_id: &str, device_key: &str) -> Result<(), ErrorCode>` ;
  - `fn revoke(&mut self, device_id: &str) -> bool` ;
  - `fn devices(&self) -> Vec<DeviceRecord>` ;
  - `pub struct PairingToken { pub value: String, pub expires_at: u64 }` ;
  - `pub struct DeviceRecord { pub id: String, pub name: String, pub key_hash: String, pub paired_at: u64, pub last_seen: Option<u64> }` (serde) ;
  - `pub struct DeviceStore { path: PathBuf }`, avec `load(path) -> io::Result<Self>`, `save(&self, &[DeviceRecord]) -> io::Result<()>` (écriture atomique : fichier temporaire puis renommage) ;
  - `pub struct RateLimiter`, avec `fn check(&mut self, ip: IpAddr, now: u64) -> bool` et `fn record_failure(&mut self, ip: IpAddr, now: u64)`.

- [ ] **Step 1 : tests.**
  - `token_is_22_chars_base64url` ;
  - `redeem_once_then_bad_token` (le deuxième `redeem` avec le même jeton renvoie `BadToken`) ;
  - `redeem_after_300s_is_expired` ;
  - `authenticate_with_returned_key_ok` ;
  - `authenticate_wrong_key_bad_token` ;
  - `revoked_device_gets_revoked` ;
  - `store_never_contains_plain_key` (le JSON relu ne contient pas la clé) ;
  - `rate_limiter_blocks_6th_failure_within_60s` ;
  - `rate_limiter_resets_after_60s` ;
  - `re_pairing_same_device_id_replaces_record`.
- [ ] **Step 2 : lancer** `cargo test pairing`. Résultat attendu : FAIL.
- [ ] **Step 3 : implémenter.** `rand::rngs::OsRng` pour l'aléa ; base64 `URL_SAFE_NO_PAD` ; SHA-256 de la clé en hex ; comparaison des hachages en temps constant (`subtle` ou comparaison manuelle) ; persistance après chaque `redeem` et chaque `revoke`.
- [ ] **Step 4 : lancer** `cargo test pairing`. Résultat attendu : PASS.
- [ ] **Step 5 : commit** `feat(core): add one-time pairing tokens and hashed device store`, puis `feat(core): add auth failure rate limiter`.

### Task 8 : Certificat auto-signé et empreinte

**Files :**
- Create : `desktop/crates/orbitale-core/src/tls.rs`

**Interfaces :**
- Produces :
  - `pub struct Identity { pub cert_der: Vec<u8>, pub key_der: Vec<u8> }` ;
  - `pub fn load_or_create_identity(dir: &Path) -> anyhow::Result<Identity>`, qui écrit `cert.der` et `key.der` ;
  - `pub fn fingerprint(cert_der: &[u8]) -> String` (SHA-256 en hex minuscule, 64 caractères) ;
  - `pub fn server_config(id: &Identity) -> anyhow::Result<Arc<rustls::ServerConfig>>` (TLS 1.3 uniquement).

- [ ] **Step 1 : tests.**
  - `creates_then_reloads_same_identity` (deux appels sur le même dossier donnent la même empreinte) ;
  - `fingerprint_is_64_lower_hex` ;
  - `fingerprint_known_vector` (empreinte de `b"orbitale"` égale à la valeur calculée avec `sha256sum`, à figer dans le test).
- [ ] **Step 2 : lancer** `cargo test tls`. Résultat attendu : FAIL.
- [ ] **Step 3 : implémenter.** `rcgen::generate_simple_self_signed(vec!["orbitale.local".into()])`.
- [ ] **Step 4 : lancer** `cargo test tls`. Résultat attendu : PASS.
- [ ] **Step 5 : commit** `feat(core): generate and persist self-signed TLS identity`.

### Task 9 : Réseau local, choix du port et URI d'appairage

**Files :**
- Create : `desktop/crates/orbitale-core/src/net.rs`, `desktop/crates/orbitale-core/src/pairing/uri.rs`

**Interfaces :**
- Produces :
  - `pub fn is_allowed_peer(ip: IpAddr) -> bool` (plages des Contraintes globales) ;
  - `pub fn private_ipv4s() -> Vec<Ipv4Addr>`, qui filtre et trie via `fn sort_private(ips: Vec<Ipv4Addr>) -> Vec<Ipv4Addr>` (192.168.* puis 10.* puis 172.16-31.*, en excluant loopback et link-local) ;
  - `pub async fn bind_with_fallback(start: u16, end: u16) -> io::Result<(TcpListener, u16)>` ;
  - `pub struct PairingUri { pub hosts: Vec<Ipv4Addr>, pub port: u16, pub token: String, pub fingerprint: String, pub pc_name: String }`, avec `fn to_uri(&self) -> String` et `fn parse(s: &str) -> Result<Self, ProtocolError>` ;
  - `pub fn qr_svg(uri: &str) -> String`.

- [ ] **Step 1 : tests.**
  - `is_allowed_peer` : 192.168.1.5 → vrai, 8.8.8.8 → faux, 127.0.0.1 → vrai ;
  - `private_ips_sorted` : [10.0.0.5, 172.20.1.1, 192.168.1.20] → 192.168 d'abord ;
  - `bind_falls_back_to_next_port` : occuper 47800 sur 127.0.0.1, puis `bind_with_fallback(47800, 47810)` renvoie 47801 ;
  - `uri_roundtrip_and_fixtures` : chaque entrée `valid` de `pairing_uris.json` donne `expected`, et chaque `invalid` est refusée ;
  - `pc_name_with_accents_is_percent_encoded` ;
  - `qr_svg_starts_with_svg_tag`.
- [ ] **Step 2 : lancer** `cargo test net uri`. Résultat attendu : FAIL.
- [ ] **Step 3 : implémenter.** `local-ip-address::list_afinet_netifas`, crate `url` pour l'encodage et l'analyse, crate `qrcode` en SVG.
- [ ] **Step 4 : lancer**. Résultat attendu : PASS.
- [ ] **Step 5 : commit** `feat(core): discover LAN addresses, bind with port fallback, build pairing URI and QR`.

### Task 10 : Serveur WSS et sessions

**Files :**
- Create : `desktop/crates/orbitale-core/src/server/mod.rs`, `server/session.rs`
- Test : `desktop/crates/orbitale-core/tests/server.rs`

**Interfaces :**
- Consumes : `PairingManager` (Task 7), `server_config` et `fingerprint` (Task 8), `bind_with_fallback` et `is_allowed_peer` (Task 9), `parse_client` (Task 6).
- Produces :
  - `pub struct ServerConfig { pub port_range: (u16, u16), pub bind: IpAddr, pub pc: PcInfo, pub first_message_timeout: Duration, pub idle_timeout: Duration, pub ping_interval: Duration }`, avec `Default` (0.0.0.0, 47800-47810, 5 s, 15 s, 5 s) ;
  - `pub enum ServerEvent { Paired { device: DeviceInfo }, Connected { device_id: String }, Disconnected { device_id: String }, Replaced { device_id: String } }` ;
  - `pub enum InputCommand { Move{dx:f32,dy:f32}, Button{btn,a}, Scroll{dx,dy}, Text(String), Key{key,mods,a}, ReleaseAll }` (sous-ensemble des entrées de `ClientMsg`, avec `impl TryFrom<ClientMsg>`) ;
  - `pub async fn start(cfg: ServerConfig, tls: Arc<rustls::ServerConfig>, pairing: Arc<Mutex<PairingManager>>, input: tokio::sync::mpsc::Sender<InputCommand>, events: tokio::sync::mpsc::Sender<ServerEvent>) -> anyhow::Result<ServerHandle>` ;
  - `pub struct ServerHandle { pub port: u16 }`, avec `async fn shutdown(self)`.
- Comportement d'une session :
  1. TLS, puis refus si le pair n'est pas autorisé.
  2. Handshake WebSocket avec `max_frame_size` à 16 Kio.
  3. Premier message `pair` ou `hello` attendu dans le délai, sinon fermeture.
  4. Vérification du rate limit, puis réponse `paired` / `welcome` / `error` (et fermeture en cas d'erreur).
  5. La session précédente reçoit l'ordre d'arrêt (un `watch` ou un `CancellationToken` partagé) et un événement `Replaced` est émis.
  6. Boucle : les entrées sont transmises à `input` ; à `ping`, répondre `pong` ; envoyer `ping` à chaque intervalle ; délai d'inactivité, puis fermeture.
  7. À la fin d'une session authentifiée : toujours envoyer `InputCommand::ReleaseAll` et émettre `Disconnected`.

- [ ] **Step 1 : tests d'intégration** dans `tests/server.rs`. Démarrer sur 127.0.0.1 avec des délais courts ; le client de test est `tokio-tungstenite` avec un vérificateur rustls qui épingle l'empreinte.
  - `pair_then_move_reaches_input_channel` ;
  - `wrong_token_gets_error_bad_token_and_close` ;
  - `hello_with_saved_key_gets_welcome` ;
  - `no_first_message_closes_after_timeout` ;
  - `idle_session_times_out` (aucun trafic, puis fermeture et `ReleaseAll` reçu) ;
  - `second_device_replaces_first` (le premier socket est fermé, événement `Replaced`) ;
  - `malformed_message_closes_session` (`"{not json"`, puis fermeture, et le serveur accepte toujours de nouvelles connexions) ;
  - `proto_mismatch_rejected` (`proto: 2`).
- [ ] **Step 2 : lancer** `cargo test --test server`. Résultat attendu : FAIL.
- [ ] **Step 3 : implémenter** `start` et `session::run`.
- [ ] **Step 4 : lancer** `cargo test`. Résultat attendu : PASS.
- [ ] **Step 5 : commit** `feat(core): add WSS server with pairing handshake and session lifecycle`, puis `test(core): cover server handshake, timeouts and replacement`.

### Task 11 : Fenêtre PC — affichage du QR

**Files :**
- Create : `desktop/src-tauri/src/state.rs`, `desktop/src-tauri/src/commands.rs`
- Modify : `desktop/src-tauri/src/main.rs`
- Modify : `desktop/ui/index.html`, `desktop/ui/src/main.ts`, `desktop/ui/src/styles.css`

**Interfaces :**
- Consumes : `start`, `PairingManager`, `PairingUri`, `qr_svg`, `load_or_create_identity`.
- Produces :
  - commandes Tauri `get_pairing() -> PairingView { svg: String, uri: String, expires_at: u64, port: u16 }` et `refresh_pairing() -> PairingView` ;
  - événements émis vers l'interface : `"pairing-changed"`, `"device-connected"` `{deviceId, name}`, `"device-disconnected"` `{deviceId}` ;
  - `AppState { pairing: Arc<Mutex<PairingManager>>, server: ServerHandle, identity_fp: String }`.

- [ ] **Step 1 : test unitaire** dans `commands.rs` : `pairing_view_contains_current_token_and_port` (construire `PairingView` à partir d'un `PairingManager` de test ; vérifier que `uri` contient `t=<token>` et `p=<port>`).
- [ ] **Step 2 : lancer** `cargo test -p orbitale-desktop`. Résultat attendu : FAIL.
- [ ] **Step 3 : implémenter.**
  - Au démarrage (`setup`) : dossier `app_data_dir`, identité, `DeviceStore`, `start(...)`.
  - Les événements serveur sont relayés vers l'interface.
  - Pour l'instant, le canal d'entrées est vidé sans effet ; Task 13 le branchera.
  - L'interface affiche le QR, le nom du PC, l'IP et le port, un compte à rebours, le bouton « Nouveau code », et rafraîchit le QR automatiquement à l'expiration.
- [ ] **Step 4 : lancer** `cargo test` (PASS), puis `npm run tauri dev`. Résultat attendu : le QR s'affiche. Le scanner avec un lecteur QR quelconque donne une URI `orbitale://pair?...` valide.
- [ ] **Step 5 : commit** `feat(desktop): start server on launch and display pairing QR`.

---

## Branche `feature/input-injection`

### Task 12 : Trait InputBackend, répartiteur et relâchement de sécurité

**Files :**
- Create : `desktop/crates/orbitale-core/src/input/mod.rs`, `input/dispatcher.rs`, `input/mock.rs`

**Interfaces :**
- Consumes : `InputCommand` (Task 10).
- Produces :
  - `pub trait InputBackend { fn move_rel(&mut self, dx: i32, dy: i32) -> anyhow::Result<()>; fn button(&mut self, b: MouseBtn, down: bool) -> anyhow::Result<()>; fn scroll(&mut self, dx: i32, dy: i32) -> anyhow::Result<()>; fn text(&mut self, s: &str) -> anyhow::Result<()>; fn key(&mut self, k: &KeyName, down: bool) -> anyhow::Result<()>; fn modifier(&mut self, m: Modifier, down: bool) -> anyhow::Result<()>; }` ;
  - `pub struct Dispatcher<B: InputBackend>`, avec `new(backend: B)`, `fn apply(&mut self, cmd: InputCommand) -> anyhow::Result<()>` et `fn backend(&self) -> &B` ;
  - `pub struct MockBackend { pub calls: Vec<Call> }`, `pub enum Call { Move(i32,i32), Button(MouseBtn,bool), Scroll(i32,i32), Text(String), Key(KeyName,bool), Mod(Modifier,bool) }`.
- Règles du répartiteur :
  - les fractions de déplacement et de défilement sont accumulées et seule la partie entière est émise ;
  - `Click` = bas puis haut ;
  - `Key Press` avec modificateurs = modificateurs bas dans l'ordre, touche bas, touche haut, modificateurs haut dans l'ordre inverse ;
  - le répartiteur mémorise les boutons, touches et modificateurs tenus (via `Down`) ;
  - `ReleaseAll` relâche tout ce qui est tenu, puis vide l'état.

- [ ] **Step 1 : tests.**
  - `subpixel_moves_accumulate` (0.4 + 0.4 + 0.4, puis un seul `Move(1,0)`) ;
  - `click_is_down_up` ;
  - `ctrl_c_press_order` ([Mod(Ctrl,true), Key(c,true), Key(c,false), Mod(Ctrl,false)]) ;
  - `release_all_on_disconnect` (Button Left Down + Key Down Shift, puis `ReleaseAll` relâche les deux) ;
  - `release_all_when_nothing_held_is_noop`.
- [ ] **Step 2 : lancer** `cargo test input`. Résultat attendu : FAIL.
- [ ] **Step 3 : implémenter.**
- [ ] **Step 4 : lancer**. Résultat attendu : PASS.
- [ ] **Step 5 : commit** `feat(core): add input dispatcher with sub-pixel accumulation and release-all safety`.

### Task 13 : Backend enigo et fil d'injection

**Files :**
- Create : `desktop/crates/orbitale-core/src/input/enigo_backend.rs`, `desktop/crates/orbitale-core/src/input/worker.rs`
- Modify : `desktop/src-tauri/src/main.rs` (brancher le canal d'entrées sur le worker)

**Interfaces :**
- Consumes : `Dispatcher`, `InputBackend`.
- Produces :
  - `pub struct EnigoBackend`, avec `EnigoBackend::new() -> anyhow::Result<Self>` ;
  - `pub fn spawn_input_worker<B: InputBackend + Send + 'static>(backend_factory: impl FnOnce() -> anyhow::Result<B> + Send + 'static) -> tokio::sync::mpsc::Sender<InputCommand>` : un thread système dédié qui crée le backend dans ce thread, reçoit les commandes avec `blocking_recv` et les passe au `Dispatcher`. En cas d'erreur, il journalise et continue.
- Correspondance enigo : `Key::Escape / Tab / Return / Backspace / Delete / UpArrow / DownArrow / LeftArrow / RightArrow / Space / Unicode(c)` ; `Control / Alt / Shift / Meta` ; `scroll(dy, Axis::Vertical)` et `scroll(dx, Axis::Horizontal)` ; `text(s)`.

- [ ] **Step 1 : test** `worker_forwards_to_backend` : worker construit avec une fabrique qui renvoie un `MockBackend` partagé (`Arc<Mutex<Vec<Call>>>`) ; envoyer Move puis ReleaseAll ; vérifier les appels.
- [ ] **Step 2 : lancer**. Résultat attendu : FAIL.
- [ ] **Step 3 : implémenter** le worker et `EnigoBackend`. Le backend enigo n'a pas de test automatique, puisqu'il bouge la vraie souris.
- [ ] **Step 4 : lancer** `cargo test` (PASS). Test manuel : dans `npm run tauri dev`, un client de test WSS (script `cargo run --example fake_phone` à créer dans `crates/orbitale-core/examples/fake_phone.rs`) appaire puis envoie un carré de déplacements et `txt "Été"`. Résultat attendu : le curseur dessine un carré et « Été » s'écrit dans le Bloc-notes.
- [ ] **Step 5 : commit** `feat(core): inject mouse and keyboard with enigo on a dedicated thread`, puis `chore(core): add fake_phone example client for manual testing`.

---

## Branche `feature/mobile-connection`

### Task 14 : Messages Dart et analyse de l'URI

**Files :**
- Create : `mobile/lib/protocol/messages.dart`, `mobile/lib/protocol/pairing_uri.dart`
- Test : `mobile/test/protocol/messages_test.dart`, `mobile/test/protocol/pairing_uri_test.dart`

**Interfaces :**
- Produces :
  - `sealed class ClientMessage { Map<String, Object?> toJson(); }`, avec les sous-classes `PairMsg(token, deviceId, deviceName)`, `HelloMsg(deviceId, deviceKey)`, `MoveMsg(dx, dy)`, `ButtonMsg(MouseBtn btn, BtnAction a)`, `ScrollMsg(dx, dy)`, `TextMsg(v)`, `KeyMsg(String key, List<Modifier> mods, KeyAction a)`, `PingMsg`, `PongMsg` ; `proto: 1` est ajouté automatiquement à pair et hello ;
  - `sealed class ServerMessage`, avec `factory ServerMessage.fromJson(Map<String, Object?>)` et les sous-classes `PairedMsg(deviceKey, pcId, pcName)`, `WelcomeMsg`, `ErrorMsg(String code)`, `ServerPing`, `ServerPong` ; un message inconnu lève `FormatException` ;
  - enums `MouseBtn`, `BtnAction`, `KeyAction`, `Modifier` (nom JSON = `name`) ;
  - `class PairingUri { final List<String> hosts; final int port; final String token; final String fingerprint; final String pcName; static PairingUri parse(String raw); }` (lève `FormatException`).

- [ ] **Step 1 : tests.**
  - Chaque fixture valide de `../protocol/fixtures/client_messages_valid.json` dont l'équivalent Dart existe : construire le message Dart, puis `toJson()` doit être égal au JSON de la fixture.
  - Chaque fixture de `server_messages.json` est acceptée par `ServerMessage.fromJson`.
  - Fixtures `pairing_uris.json` : les valides donnent `expected`, les invalides lèvent une erreur.
- [ ] **Step 2 : lancer** `flutter test test/protocol`. Résultat attendu : FAIL.
- [ ] **Step 3 : implémenter.** `Uri.parse` ; vérifier le schéma `orbitale`, l'hôte `pair`, `v == 1`, le port entre 1 et 65535, chaque IP privée, l'empreinte de 64 caractères hex et le jeton de 22 caractères.
- [ ] **Step 4 : lancer**. Résultat attendu : PASS.
- [ ] **Step 5 : commit** `feat(mobile): add protocol messages and pairing URI parser`.

### Task 15 : PC connus (stockage sécurisé)

**Files :**
- Create : `mobile/lib/storage/known_pcs_store.dart`, `mobile/lib/storage/device_identity.dart`
- Test : `mobile/test/storage/known_pcs_store_test.dart`

**Interfaces :**
- Produces :
  - `class KnownPc { pcId, name, hosts, port, fingerprint, deviceKey; DateTime lastConnected; toJson / fromJson }` ;
  - `abstract class SecureKv { Future<String?> read(String k); Future<void> write(String k, String v); Future<void> delete(String k); }`, avec `FlutterSecureKv` (prod) et `MemoryKv` (tests) ;
  - `class KnownPcsStore { KnownPcsStore(SecureKv kv); Future<List<KnownPc>> list(); Future<void> upsert(KnownPc pc); Future<void> remove(String pcId); }` (une seule clé `known_pcs` en JSON ; liste triée par `lastConnected` décroissant) ;
  - `class DeviceIdentity { static Future<String> deviceId(SecureKv kv); }` : un UUID v4 généré une fois et stocké sous `device_id`.

- [ ] **Step 1 : tests.** `upsert_then_list`, `upsert_same_pcId_replaces`, `remove`, `list_sorted_by_last_connected`, `device_id_stable_across_calls`.
- [ ] **Step 2 : lancer**. Résultat attendu : FAIL.
- [ ] **Step 3 : implémenter.**
- [ ] **Step 4 : lancer**. Résultat attendu : PASS.
- [ ] **Step 5 : commit** `feat(mobile): store known PCs and device id in secure storage`.

### Task 16 : Client WSS épinglé et contrôleur de connexion

**Files :**
- Create : `mobile/lib/connection/pinned_socket.dart`, `mobile/lib/connection/connection_controller.dart`
- Test : `mobile/test/connection/connection_controller_test.dart`

**Interfaces :**
- Consumes : `ClientMessage`, `ServerMessage`, `PairingUri`, `KnownPcsStore`, `DeviceIdentity`.
- Produces :
  - `typedef SocketConnector = Future<RemoteSocket> Function(String host, int port, String fingerprint, Duration timeout)` ;
  - `abstract class RemoteSocket { Stream<String> get incoming; void send(String text); Future<void> close(); }` ;
  - `Future<RemoteSocket> connectPinned(...)` (prod) : `HttpClient()..badCertificateCallback = (cert, _, __) => sha256.convert(cert.der).toString() == fingerprint`, puis `WebSocket.connect('wss://$host:$port/', customClient: client)` ;
  - `sealed class ConnState` : `Idle`, `Connecting`, `Connected(String pcName)`, `Failed(String code)` (codes du protocole + `unreachable`) ;
  - `class ConnectionController extends Notifier<ConnState>`, avec `Future<void> pair(PairingUri uri)`, `Future<void> reconnect(KnownPc pc)`, `void send(ClientMessage m)` (ignoré si non connecté), `Future<void> disconnect()`, `void onAppResumed()` et `void onAppPaused()` ;
  - providers : `connectionProvider`, `socketConnectorProvider` (surchargeable en test), `knownPcsStoreProvider`.
- Comportement :
  - essayer les `hosts` dans l'ordre, avec 2 s maximum chacun ;
  - après `paired`, faire un `upsert` du `KnownPc` ;
  - `ping` toutes les 5 s, `Failed('unreachable')` après 15 s sans trafic ;
  - mise en pause : fermeture ; reprise : `reconnect` vers le dernier PC.

- [ ] **Step 1 : tests** avec un faux `SocketConnector` et un faux socket scriptable.
  - `tries_hosts_in_order` : le premier hôte échoue, le deuxième réussit, puis `Connected`.
  - `pair_success_stores_known_pc`.
  - `bad_token_sets_failed_bad_token`.
  - `reconnect_sends_hello_with_saved_key`.
  - `reconnects_on_resume`.
  - `keepalive_timeout_sets_unreachable` (avec `fake_async`).
- [ ] **Step 2 : lancer**. Résultat attendu : FAIL.
- [ ] **Step 3 : implémenter.**
- [ ] **Step 4 : lancer**. Résultat attendu : PASS.
- [ ] **Step 5 : commit** `feat(mobile): add certificate-pinned WSS client and connection controller`.

### Task 17 : Écrans Accueil et Scanner

**Files :**
- Create : `mobile/lib/screens/scanner_screen.dart`
- Modify : `mobile/lib/screens/home_screen.dart`, `mobile/lib/app.dart`, ARB FR/EN
- Test : `mobile/test/screens/home_screen_test.dart`

**Interfaces :**
- Consumes : `connectionProvider`, `knownPcsStoreProvider`, `PairingUri.parse`.
- Produces : l'écran d'accueil affiche la liste des PC connus (toucher = `reconnect`, glisser = supprimer) et un gros bouton « Scanner le QR code ». Le scanner (`MobileScanner`) lit le premier code `orbitale://`, appelle `pair`, puis ouvre `/remote` une fois `Connected`. Erreurs traduites : `bad_token` → « Code expiré, affichez un nouveau QR sur le PC » ; `unreachable` → « PC introuvable : même Wi-Fi ? ».

- [ ] **Step 1 : tests de widgets.**
  - `shows_known_pcs` ;
  - `empty_state_shows_scan_hint` ;
  - `failed_state_shows_translated_error` (en `fr` et en `en`).
- [ ] **Step 2 : lancer**. Résultat attendu : FAIL.
- [ ] **Step 3 : implémenter.** Ajouter la permission caméra : Android `CAMERA` ; iOS `NSCameraUsageDescription`, avec le texte final dans Task 24.
- [ ] **Step 4 : lancer** `flutter test` (PASS). Test manuel sur un téléphone Android : scanner le QR du PC. Résultat attendu : l'app passe à l'écran Télécommande.
- [ ] **Step 5 : commit** `feat(mobile): add home screen with known PCs and QR scanner`.

---

## Branche `feature/touchpad`

### Task 18 : Accumulateur de mouvement et interpréteur de gestes

**Files :**
- Create : `mobile/lib/touchpad/motion_accumulator.dart`, `mobile/lib/touchpad/gesture_interpreter.dart`
- Test : `mobile/test/touchpad/gesture_interpreter_test.dart`, `mobile/test/touchpad/motion_accumulator_test.dart`

**Interfaces :**
- Consumes : `ClientMessage` et ses sous-classes.
- Produces :
  - `class MotionAccumulator { MotionAccumulator({double sensitivity = 1.0}); void add(double dx, double dy, Duration dt); MoveMsg? flush(); }`. Il applique `sensitivity` et une accélération croissante avec la vitesse ; la courbe est laissée au développeur, mais doit rester monotone. `flush()` renvoie `null` s'il n'y a rien à envoyer.
  - `class GestureInterpreter { GestureInterpreter({required void Function(ClientMessage) emit, required MotionAccumulator motion, bool naturalScroll = false}); void pointerDown(int id, Offset p, Duration t); void pointerMove(int id, Offset p, Duration t); void pointerUp(int id, Offset p, Duration t); void cancel(); }`.
- Règles de gestes (constantes nommées dans le fichier) :
  - `tapMaxDuration = 200 ms`, `tapSlop = 10 px` ;
  - un doigt qui bouge : déplacement vers `motion` ;
  - tap à un doigt : `ButtonMsg(left, click)` ;
  - tap à deux doigts : `ButtonMsg(right, click)` ;
  - deux doigts qui bougent : `ScrollMsg`, inversé si `naturalScroll` ;
  - tap puis appui maintenu dans les 300 ms : `ButtonMsg(left, down)`, puis déplacements, puis `up` au relâchement ;
  - `cancel()` pendant un glisser : `ButtonMsg(left, up)`.

- [ ] **Step 1 : tests.**
  - `single_tap_emits_left_click` ;
  - `slow_press_is_not_tap` ;
  - `two_finger_tap_emits_right_click` ;
  - `two_finger_drag_emits_scroll` ;
  - `natural_scroll_inverts` ;
  - `tap_and_hold_drags` ;
  - `cancel_during_drag_releases_button` ;
  - `accumulator_flush_null_when_idle` ;
  - `higher_speed_moves_further` (même distance, `dt` plus court, plus grand déplacement).
- [ ] **Step 2 : lancer**. Résultat attendu : FAIL.
- [ ] **Step 3 : implémenter.**
- [ ] **Step 4 : lancer**. Résultat attendu : PASS.
- [ ] **Step 5 : commit** `feat(mobile): add gesture interpreter and pointer acceleration`.

### Task 19 : Écran Télécommande (pavé) et Réglages

**Files :**
- Create : `mobile/lib/touchpad/touchpad_view.dart`, `mobile/lib/screens/remote_screen.dart`, `mobile/lib/screens/settings_screen.dart`, `mobile/lib/settings/settings.dart`
- Test : `mobile/test/settings/settings_test.dart`, `mobile/test/screens/remote_screen_test.dart`

**Interfaces :**
- Consumes : `GestureInterpreter`, `MotionAccumulator`, `connectionProvider`.
- Produces :
  - `class Settings { final double sensitivity; final bool naturalScroll; final bool haptics; final Locale? locale; copyWith }` avec les valeurs par défaut `1.0`, `false`, `true`, `null` ;
  - `class SettingsNotifier extends AsyncNotifier<Settings>`, persisté dans `shared_preferences` ;
  - `settingsProvider`.
  - `TouchpadView` : un `Listener` relié à l'interpréteur, et un `Ticker` qui appelle `motion.flush()` à chaque frame (≤ 120 Hz) puis `send`. Un retour haptique léger est joué sur clic si `haptics` est activé.
  - `RemoteScreen` : pavé plein écran, barre du haut (nom du PC, état, bouton clavier, réglages), retour à l'accueil si `Failed`. L'écran reste allumé pendant la télécommande, via le paquet `wakelock_plus`.

- [ ] **Step 1 : tests.**
  - `settings_persist_and_reload` ;
  - `tap_on_touchpad_sends_left_click` (test de widget avec un faux contrôleur qui capture les messages) ;
  - `failed_state_pops_to_home`.
- [ ] **Step 2 : lancer**. Résultat attendu : FAIL.
- [ ] **Step 3 : implémenter.**
- [ ] **Step 4 : lancer** `flutter test` (PASS). Test manuel : le curseur suit le doigt sans saccade ; le tap fait un clic ; deux doigts font défiler une page web.
- [ ] **Step 5 : commit** `feat(mobile): add remote screen with touchpad and settings`.

---

## Branche `feature/keyboard`

### Task 20 : Composition clavier (pur Dart)

**Files :**
- Create : `mobile/lib/keyboard/text_diff.dart`, `mobile/lib/keyboard/key_composer.dart`
- Test : `mobile/test/keyboard/text_diff_test.dart`, `mobile/test/keyboard/key_composer_test.dart`

**Interfaces :**
- Produces :
  - `class TextDiff { final int deleted; final String inserted; static TextDiff compute(String before, String after); }` (préfixe commun ; compte les graphèmes avec `package:characters`) ;
  - `class KeyComposer { KeyComposer(void Function(ClientMessage) emit); Set<Modifier> get sticky; void toggleSticky(Modifier m); void special(String key); void onTextChanged(String before, String after); }`.
- Règles :
  - `deleted` → n × `KeyMsg('backspace', press)` ;
  - `inserted` avec des modificateurs collants et un seul caractère → `KeyMsg(char, sticky, press)`, puis les modificateurs collants sont vidés ;
  - sinon `TextMsg`, découpé par `chunkText` en morceaux de 1024 caractères au plus, sans couper un graphème ;
  - `special(k)` → `KeyMsg(k, sticky, press)`, puis les modificateurs collants sont vidés ;
  - `static List<String> chunkText(String s, {int max = 1024})`.

- [ ] **Step 1 : tests.**
  - `diff_append` ("ab" → "abc" : 0 supprimé, "c" inséré) ;
  - `diff_backspace` ;
  - `diff_replace_selection` ;
  - `diff_emoji_counts_one_grapheme` ;
  - `ctrl_then_c_sends_key_with_mods_and_clears_sticky` ;
  - `plain_text_sends_txt` ;
  - `chunks_long_text_on_grapheme_boundaries` (texte de 3000 caractères avec des 👨‍👩‍👧 : morceaux ≤ 1024, concaténation identique, aucun graphème coupé) ;
  - `special_enter_with_shift`.
- [ ] **Step 2 : lancer**. Résultat attendu : FAIL.
- [ ] **Step 3 : implémenter.**
- [ ] **Step 4 : lancer**. Résultat attendu : PASS.
- [ ] **Step 5 : commit** `feat(mobile): add keyboard composer with sticky modifiers and text chunking`.

### Task 21 : Interface clavier

**Files :**
- Create : `mobile/lib/keyboard/keyboard_panel.dart`
- Modify : `mobile/lib/screens/remote_screen.dart`, ARB FR/EN
- Test : `mobile/test/keyboard/keyboard_panel_test.dart`

**Interfaces :**
- Consumes : `KeyComposer`, `connectionProvider`.
- Produces : `KeyboardPanel`. Un `TextField` caché garde le focus quand le panneau est ouvert, et ses changements passent par `onTextChanged`. Le texte est remis à une sentinelle d'un espace après chaque envoi, pour que le retour arrière reste détectable sur un champ vide. Barre de touches : Échap, Tab, Entrée, ⌫, Suppr, ←↑↓→, et les bascules collantes Ctrl, Alt, Maj, Win (état visible).

- [ ] **Step 1 : tests de widgets.**
  - `typing_sends_txt` ;
  - `ctrl_toggle_then_type_c_sends_ctrl_c` ;
  - `backspace_on_empty_field_still_sends_backspace` ;
  - `enter_button_sends_enter`.
- [ ] **Step 2 : lancer**. Résultat attendu : FAIL.
- [ ] **Step 3 : implémenter.**
- [ ] **Step 4 : lancer** `flutter test` (PASS). Test manuel : taper « Été 2026 » dans le Bloc-notes, puis Ctrl+A et Ctrl+C. Résultat attendu : le texte est identique et sélectionné.
- [ ] **Step 5 : commit** `feat(mobile): add keyboard panel with special keys bar`.

---

## Branche `feature/devices-management`

### Task 22 : Appareils appairés, révocation et notification

**Files :**
- Modify : `desktop/src-tauri/src/commands.rs`, `desktop/src-tauri/src/main.rs`, `desktop/src-tauri/Cargo.toml` (`tauri-plugin-notification`, `tauri-plugin-autostart`), `desktop/src-tauri/capabilities/default.json`
- Modify : `desktop/ui/src/main.ts`, `desktop/ui/index.html`, `desktop/ui/src/styles.css`
- Modify : `desktop/crates/orbitale-core/src/server/mod.rs` (fermer la session d'un appareil révoqué)

**Interfaces :**
- Consumes : `PairingManager::devices` et `revoke`, `ServerEvent`.
- Produces :
  - commandes `list_devices() -> Vec<DeviceView { id, name, paired_at, last_seen, connected: bool }>`, `revoke_device(id: String) -> bool`, `get_autostart() -> bool`, `set_autostart(enabled: bool)` ;
  - `ServerHandle::kick(device_id: &str)` ;
  - notification système à `ServerEvent::Paired` : « <nom> est maintenant appairé » ;
  - icône dans la barre des tâches, avec un menu Afficher / Quitter ; fermer la fenêtre la masque au lieu de quitter ;
  - commande `firewall_rule_present() -> bool` (lit `netsh advfirewall firewall show rule name="Télécommande Orbitale"`). Si elle est absente, la fenêtre affiche un bandeau qui explique comment autoriser l'appli sur les réseaux privés.

- [ ] **Step 1 : test** dans `tests/server.rs` : `revoked_device_is_kicked_and_cannot_hello` (appairer, révoquer, puis `kick` : le socket est fermé et un nouveau `hello` reçoit `error revoked`).
- [ ] **Step 2 : lancer**. Résultat attendu : FAIL.
- [ ] **Step 3 : implémenter** `kick`, les commandes, les plugins, la barre des tâches et la liste des appareils dans l'interface (bouton « Révoquer »).
- [ ] **Step 4 : lancer** `cargo test` (PASS). Test manuel : appairer le téléphone (une notification apparaît), révoquer (le téléphone revient à l'accueil avec « Appareil révoqué »).
- [ ] **Step 5 : commit** `feat(desktop): list and revoke paired devices`, puis `feat(desktop): add tray icon, pairing notification and autostart option`.

---

## Branche `feature/i18n-fr-en`

### Task 23 : Traductions complètes et cohérence

**Files :**
- Modify : `mobile/lib/l10n/app_fr.arb`, `mobile/lib/l10n/app_en.arb`
- Create : `mobile/ios/Runner/fr.lproj/InfoPlist.strings`, `mobile/ios/Runner/en.lproj/InfoPlist.strings`
- Modify : `mobile/ios/Runner/Info.plist` (`CFBundleLocalizations` : fr, en ; `CFBundleDevelopmentRegion` : fr)
- Create : `mobile/test/l10n/arb_consistency_test.dart`
- Create : `mobile/lib/screens/about_screen.dart` (version, licence, lien vers la politique de confidentialité, licences open source via `showLicensePage`)

- [ ] **Step 1 : tests.**
  - `fr_and_en_have_same_keys` (lire les deux ARB et comparer les clés hors `@`) ;
  - `no_hardcoded_strings` : script de test qui cherche `Text('` avec une chaîne littérale dans `lib/screens` et `lib/keyboard` ; résultat attendu : aucun.
- [ ] **Step 2 : lancer**. Résultat attendu : FAIL, si des chaînes restent en dur.
- [ ] **Step 3 : implémenter.** Déplacer toutes les chaînes dans les ARB, puis ajouter l'écran À propos.
- [ ] **Step 4 : lancer** `flutter test` et `flutter analyze`. Résultat attendu : PASS.
- [ ] **Step 5 : commit** `feat(mobile): complete French and English translations`, puis `feat(mobile): add about screen with licenses`.

---

## Branche `chore/store-compliance`

### Task 24 : Conformité aux stores

**Files :**
- Create : `docs/privacy-policy.md` (FR + EN : aucune donnée collectée, caméra pour le QR uniquement, communication uniquement sur le réseau local, aucune donnée transmise à un tiers, contact = issues GitHub)
- Create : `mobile/assets/icon/icon.png` (1024×1024) et `mobile/assets/icon/icon_foreground.png`, puis génération avec `flutter_launcher_icons` (icône adaptative Android, icônes iOS)
- Create : configuration `flutter_native_splash` dans `mobile/pubspec.yaml`
- Modify : `mobile/android/app/build.gradle.kts` (`applicationId "com.topsic.orbitale"`, `minSdk 24`, `targetSdk 36`, `signingConfigs.release` lu depuis `key.properties` s'il existe, sinon la signature debug avec un avertissement)
- Create : `mobile/android/key.properties.example`
- Modify : `mobile/android/app/src/main/AndroidManifest.xml` (`CAMERA`, `INTERNET`, `<uses-feature android:name="android.hardware.camera" android:required="false"/>`, `android:label="@string/app_name"`, pas de `usesCleartextTraffic`)
- Create : `mobile/android/app/src/main/res/values/strings.xml` et `values-fr/strings.xml` (`app_name`)
- Modify : `mobile/ios/Runner/Info.plist` (`NSCameraUsageDescription`, `NSLocalNetworkUsageDescription`, `CFBundleDisplayName`), `mobile/ios/Podfile` (`platform :ios, '13.0'`)
- Create : `mobile/ios/Runner/PrivacyInfo.xcprivacy` (pas de suivi, aucune donnée collectée, raisons d'API requises pour `UserDefaults` : `CA92.1`)
- Create : `docs/store-listing.md` (titre, description courte et longue FR/EN, catégories, réponses au formulaire « Sécurité des données » de Play et aux étiquettes de confidentialité App Store)
- Create : `docs/release-checklist.md`
- Create : `.github/workflows/pages.yml` (publication de `docs/privacy-policy.md` sur GitHub Pages)

- [ ] **Step 1 : vérifier la config Android** : `cd mobile && flutter build appbundle --release`. Résultat attendu : `app-release.aab` généré, avec un avertissement de signature debug si `key.properties` est absent.
- [ ] **Step 2 : vérifier le manifeste fusionné** : `aapt2 dump permissions build/app/outputs/apk/release/app-release.apk`, après `flutter build apk --release`. Résultat attendu : uniquement `CAMERA` et `INTERNET`, plus les permissions ajoutées par les plugins (à justifier une par une dans `store-listing.md`).
- [ ] **Step 3 : vérifier iOS** par la CI : `flutter build ios --no-codesign` doit passer ; `plutil -lint` sur `Info.plist` et `PrivacyInfo.xcprivacy` est ajouté au job macOS.
- [ ] **Step 4 : `flutter test` et `flutter analyze`.** Résultat attendu : PASS.
- [ ] **Step 5 : commit** — un commit par sujet : `docs: add privacy policy and store listing`, `chore(mobile): add app icons and splash screen`, `chore(android): configure release signing and SDK levels`, `chore(ios): add usage descriptions and privacy manifest`, `ci: publish privacy policy to GitHub Pages`.

---

## Branche `release/1.0.0`

### Task 25 : Release 1.0.0

**Files :**
- Modify : `CHANGELOG.md` (section `[1.0.0] - <date>`)
- Modify : `desktop/src-tauri/tauri.conf.json`, `desktop/src-tauri/Cargo.toml`, `desktop/crates/orbitale-core/Cargo.toml`, `desktop/package.json`, `mobile/pubspec.yaml` (versions alignées sur 1.0.0)
- Create : `.github/workflows/release.yml` (sur tag `v*` : build NSIS Windows et AAB / APK, attachés à une GitHub Release en brouillon)
- Modify : `desktop/src-tauri/tauri.conf.json` (hook NSIS `windows/hooks.nsh` : règle de pare-feu `netsh advfirewall firewall add rule name="Télécommande Orbitale" dir=in action=allow protocol=TCP localport=47800-47810 profile=private program="$INSTDIR\\Télécommande Orbitale.exe"` à l'installation, suppression à la désinstallation)
- Create : `desktop/src-tauri/windows/hooks.nsh`

- [ ] **Step 1 : `git checkout -b release/1.0.0 develop`**, puis aligner les versions et compléter le CHANGELOG.
- [ ] **Step 2 : vérification complète.** `cargo test`, `cargo clippy -- -D warnings`, `flutter test`, `flutter analyze`, `npm run tauri build`. Résultat attendu : tout passe, et l'installeur NSIS est généré dans `desktop/target/release/bundle/nsis/`.
- [ ] **Step 3 : dérouler `docs/release-checklist.md`** sur le PC et un téléphone Android : installation, règle de pare-feu créée, appairage, souris, clavier avec accents, Ctrl+C, reconnexion après coupure du Wi-Fi, révocation, désinstallation.
- [ ] **Step 4 : commit** `chore(release): bump version to 1.0.0`, puis `build(desktop): add firewall rule to NSIS installer`, puis `ci: add release workflow`.
- [ ] **Step 5 : PR `release/1.0.0` → `main`**, fusion, puis `git tag -a v1.0.0 -m "Télécommande Orbitale 1.0.0"`, `git push origin v1.0.0`, et fusion de `main` dans `develop`.
