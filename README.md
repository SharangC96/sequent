# Sequent

An offline multiplayer **Sequence**-style card-and-board strategy game built with **Flutter (Android-first, portable to iOS)**. Play with friends locally over **Bluetooth Classic (RFCOMM)** with zero internet and no Google Play Services required, or use **Pass & Play** on a single phone for 2–12 players.

## Screenshots

| Home | Active Board & Outlines | Dead Card Assist | One-Eyed Jack (`CUT`) |
| :---: | :---: | :---: | :---: |
| <img src="docs/screenshots/home.png" alt="Sequent Home Screen" width="200" /> | <img src="docs/screenshots/board_gameplay.png" alt="Sequent Board with Sequence Lock and Outlines" width="200" /> | <img src="docs/screenshots/dead_card_assist.png" alt="Dead Card Highlight and Discard & Draw" width="200" /> | <img src="docs/screenshots/one_eyed_jack.png" alt="One-Eyed Jack Removal Targets" width="200" /> |

*Rendered directly from the Flutter widgets (`HomeScreen` and `GameScreen`).*

## Features

### Classic Sequence Rules
- Canonical **10×10 board** (4 wild/FREE corners + 96 spaces — every non-Jack card appears exactly twice)
- **104-card double deck** including:
  - **Two-Eyed Jacks (`J♣`, `J♦`)** — wild, place a chip on any open non-corner space
  - **One-Eyed Jacks (`J♠`, `J♥`)** — remove an opponent's chip (except locked chips inside a completed sequence)
- Official hand sizes for **2–12 players** (7/6/5/4/3 cards)
- **2 teams** win with **2 sequences** (sharing at most 1 overlapping chip); **3 teams** win with **1 sequence**
- Locked completed sequences display a glowing line and golden star halo

### Built-in Smart Assist Features (enabled by default, toggleable)
1. **Board Card Outlining** — During your turn, every open space on the board matching a card in your hand is clearly outlined in your team color. Tapping a card pulses its exact valid targets (and highlights removable opponent chips for one-eyed Jacks).
2. **Dead Card Highlighting** — Cards whose both matching board spaces are occupied are highlighted in your hand with a red `DEAD` badge and a one-tap **Discard & Draw** button that replaces the card without losing your turn.
3. **Clean Draw Pile** — Whenever both spaces of a card become occupied, any matching copies still sitting in the draw pile are automatically pruned into the **Cleaned** pile so players don't waste turns drawing dead cards. Tap the broom badge in the top bar anytime to inspect pruned cards. (If a one-eyed Jack later frees up a space, pruned copies are optionally restored back into the draw pile and reshuffled.)

### Offline Local Multiplayer
- **Bluetooth Classic (RFCOMM)** host-hub architecture implemented directly in Kotlin (`BluetoothBridge.kt`) over Flutter `MethodChannel` / `EventChannel`:
  - No internet, Wi-Fi router, or Google Play Services required
  - Host-authoritative state synchronization using JSON-lines framing
  - **Anti-peek sanitization**: each connected phone only receives its own hand cards and opponents' hand counts
  - Proper runtime permission handling for Android 12+ (`BLUETOOTH_SCAN`, `BLUETOOTH_CONNECT`, `BLUETOOTH_ADVERTISE`) and legacy Android ≤ 11
  - Note: Bluetooth Classic piconets typically support up to ~7 simultaneous connected devices per host. Use **Pass & Play** (with built-in privacy handoff curtain) for larger groups up to 12 players.
- **Transport abstraction**: [`GameTransport`](lib/multiplayer/game_transport.dart) keeps multiplayer decoupled from the game engine so Wi-Fi LAN or iOS MultipeerConnectivity can be added later.

## Project Structure

```text
lib/
  main.dart
  models/        # Card, canonical 10x10 BoardLayout, GameConfig, GameState
  engine/        # Pure GameEngine + all 3 smart assist features
  multiplayer/   # Wire protocol, GameTransport, BluetoothClassicTransport, GameController
  ui/            # Tabletop felt theme, widgets, Home/Lobby/Game screens
android/app/src/main/kotlin/com/sequent/sequent/
  BluetoothBridge.kt
  MainActivity.kt
test/
  game_engine_test.dart
  widget_test.dart
```

## Development

```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --debug
```

## Download APK (GitHub Actions)

Every push to `main` (and every pull request or manual **Run workflow**) runs the **Build Android APK** workflow ([`.github/workflows/build-apk.yml`](.github/workflows/build-apk.yml)) and uploads an installable APK under the run's **Artifacts** section (`sequent-android-release-apk`, kept for 30 days).

- To trigger a build manually (`release` or `debug`), go to **Actions → Build Android APK → Run workflow**.
- To publish a permanent download on the **Releases** page, push a version tag (for example `git tag v1.0.0 && git push origin v1.0.0`).
- Note: `release` APKs are currently signed with Android's default debug key (see `android/app/build.gradle.kts`) so they can be sideloaded directly for testing with friends. Replace that signing config with your own keystore before publishing to the Play Store.
