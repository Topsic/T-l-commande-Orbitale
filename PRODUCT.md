# Product

<!-- impeccable:product-schema 1 -->

## Platform

android (Flutter phone app, iOS later, one custom design across both) plus a Windows companion window (Tauri webview, `desktop/ui/`). No marketing site: GitHub Pages only hosts the privacy policy the stores require.

## Users

People with a Windows PC who want to drive it from the couch, the bed or across the room: a film on the TV, music, a presentation, a game. They hold the phone in one hand, often in a dim room, eyes on the big screen.

## Product Purpose

Télécommande Orbitale (English: Orbital Remote) turns a phone into the PC's mouse, keyboard and Xbox controller. One QR scan pairs them. The site's job is to get the visitor to download both halves: the Windows app and the phone app.

## Positioning

- Pairing is one scan, with no account and no cloud: everything stays on the home Wi-Fi.
- The connection is encrypted with TLS 1.3 and pinned by the QR code.
- It is free and open source.
- One phone app covers four things: a touchpad, a full keyboard, a one-handed mode with custom shortcuts, and a real Xbox 360 controller that games recognize (through ViGEmBus).

## Operating Context

- Same Wi-Fi network only, and it must be set as a private network.
- PC: Windows 10 or 11. Phone: Android, and iOS later.
- Downloads come from GitHub Releases (Windows installer, Android APK). The apps are not in the stores yet.
- The installer is not code-signed yet, so Windows SmartScreen warns on first run.
- The gamepad needs the ViGEmBus driver on the PC.

## Capabilities and Constraints

- **Touchpad**: move, click, two-finger right-click and scrolling, drag and drop.
- **Keyboard**: accents and emoji, special keys, Ctrl/Alt/Shift/Win, F1–F12.
- **One-hand mode**: click buttons under the thumb, a mirror layout for the left hand, and 18 built-in shortcuts plus up to 30 custom ones (key combinations or text to type).
- **Gamepad**: two sticks, D-pad, A B X Y, triggers, rumble relayed to the phone, adjustable dead zone.
- **Themes**: 6 themes plus a free accent color. The PC window follows the phone's theme.
- **Devices**: known PCs reconnect automatically, and devices can be revoked from the PC.
- **Site**: bilingual, French by default with English.

## Brand Commitments

- Names: « Télécommande Orbitale » (FR), "Orbital Remote" (EN), « Orbitale » on the phone.
- Logo: `assets/brand/logo.svg`.
- The apps are dark with an orbit motif. The user chose to KEEP this Orbit spirit (dark night sky, planet, orbit ring, cyan, sun-gold) and push its finish much further rather than replace it.
- Voice: plain, direct, slightly warm, no hype.
- The user asked that it never read as AI-made (« unslop »).

## Evidence on Hand

- App code: `mobile/lib/` (theme in `theme.dart`), PC window `desktop/ui/`.
- Real features and the changelog: CHANGELOG.md.
- Privacy policy: docs/privacy-policy.md.
- Store texts: docs/store-listing.md.
- Releases: https://github.com/Topsic/T-l-commande-Orbitale/releases
- There are no testimonials, user counts, ratings or press. Never invent any.

## Product Principles

1. Eyes stay on the PC: controls are found by thumb, with feedback by touch and sound of the PC, not by reading.
2. Say what it really does, including the caveats (SmartScreen, private network, the driver for the gamepad).
3. Privacy is the product, not a footnote.
4. One phone, several controllers: each mode earns its place with a concrete situation.

## Accessibility & Inclusion

- WCAG 2.2 AA.
- Usable with the keyboard alone.
- Honors reduced motion.
