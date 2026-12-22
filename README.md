# Dots & Boxes

A cross-platform **Dots & Boxes** game built with **Flutter**, targeting **Android**, **iOS**, **Windows**, and **Web** from a single codebase.

## Features

- **Game Modes**
  - **1 Player (vs Computer):** Play against a 3-tier AI opponent.
  - **2 Players (Pass & Play):** Local multiplayer on the same device.
- **AI Difficulty Levels**
  - **Easy:** Relaxed play with a 50% chance to take scoring moves, otherwise random.
  - **Medium:** Always captures 3-sided boxes and avoids creating easy giveaways.
  - **Hard:** Uses a chain-minimization heuristic to offer the opponent the smallest chain when forced to sacrifice boxes.
- **Board Sizes & Mobile Presets**
  - Square grids: **5 × 5**, **10 × 10**, **20 × 20** (number of boxes)
  - Portrait phone presets: **5 × 8 Portrait**, **7 × 10 Portrait**
  - Automatic **pinch/scroll zoom and drag-to-pan** (`InteractiveViewer`) for boards 10×10 and larger.
- **Generous Touch & Mouse Input**
  - Taps and clicks snap to the nearest unclaimed edge within a broad radius (up to 48% of a cell size, minimum 22 logical pixels).
  - Hover preview on desktop/web and bold highlighting for the most recent move.
- **Player Customization**
  - Editable names for both players.
  - 8 high-contrast player colors (prevents both players from picking the same color).
- **Persistent Scoreboard & Match History**
  - Automatically saves completed matches locally via `shared_preferences`.
  - Includes an **All-Time Leaders** summary (wins, games played, total boxes) and a dated **Match History** showing the winner, final score, board size, mode/difficulty, and timestamp.
- **Quality of Life**
  - **Undo** (in vs-AI mode, undoes back to the human player's last turn).
  - **Hint** button that highlights a strong suggested edge in amber.
  - Live progress bar, active-turn indicator, haptic feedback, and automatic **light/dark theme** support.

## Project Structure

```text
lib/
├── main.dart                       # App entry point & Material 3 theming
├── models/
│   └── game_models.dart            # Enums, board presets, colors, PlayerConfig, Edge, MatchRecord
├── logic/
│   ├── game_engine.dart            # Pure Dart rules engine (turns, scoring, undo, clone)
│   └── ai_player.dart              # Easy / Medium / Hard AI logic
├── services/
│   └── scoreboard_service.dart     # Local persistence using shared_preferences
├── widgets/
│   └── board_widget.dart           # CustomPainter board + broad hit-testing + hover preview
└── screens/
    ├── home_screen.dart            # Mode, difficulty, board size & player setup
    ├── game_screen.dart            # Active game UI, scoreboard bar, Undo/Hint/Restart
    └── scoreboard_screen.dart      # All-time leaderboard & match history
test/
└── widget_test.dart                # Unit and widget tests
```

## Getting Started

### Prerequisites

- [Flutter SDK](https://docs.flutter.dev/get-started/install) (developed with Flutter 3.50.0 / Dart 3.14.0)

### Install Dependencies

```bash
flutter pub get
```

### Run the App

```bash
flutter run -d chrome    # Web
flutter run -d windows   # Windows desktop
flutter run -d android   # Android device or emulator
flutter run -d ios       # iOS simulator or device (requires macOS)
```

### Analyze & Test

```bash
flutter analyze
flutter test
```

## Building for Release

```bash
flutter build apk        # Android APK
flutter build appbundle  # Android App Bundle (Play Store)
flutter build ios        # iOS (macOS + Xcode required)
flutter build windows    # Windows desktop executable
flutter build web        # Static web bundle (build/web)
```
