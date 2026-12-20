# NES300 (v0.1.0)

NES300 is a Flutter app that bundles a retro NES game library and a custom NES emulator written in Dart. It presents a collection of 150 NES titles organized across 15 pages, with on-screen touch controls, keyboard support, and configurable control layout.

## Features

- **Game library browser**: opens directly on the page 1 game selection, with 15 pages of 10 games each (150 titles total) navigable with the on-screen controls or keyboard.
- **Feedback form**: share a username and message from the game menu or control settings.
- **Built-in NES emulator**: Custom Dart implementation covering the CPU, PPU, APU, cartridge loading, and mappers (see `lib/nes/`).
- **On-screen controls**: D-pad (cross or analog stick style), A/B buttons, SELECT/START, and optional turbo A/B buttons.
- **Control customization**:
  - Open settings directly from the game selection screen or the in-game menu.
  - Toggle turbo buttons.
  - Choose control visibility: always show, auto hide, or hidden (tap the screen to reveal).
  - Switch direction control between cross (+) and analog.
  - Adjust the gap between A/B, SELECT/START, and turbo A/B buttons.
  - Drag control groups to reposition them on the game screen and save/reset the layout.
- **Keyboard support** (desktop/web):
  - Arrow keys or `W/A/S/D`: D-pad
  - `J`: B, `K`: A
  - `U`: Turbo B, `I`: Turbo A
  - `Enter`: START, `Shift`: SELECT
  - `Esc`: Back/exit
- **Audio**: NES APU audio output via `flutter_soloud`.
- **Mobile-friendly play view**: Immersive fullscreen mode on Android/iOS during gameplay.
- **Adaptive video area**: The game list and emulator use a fixed 256x240 base screen with a padded retro bezel in both portrait and landscape. The resampled background artwork and the menu text share that exact base resolution, so the entire image fills the base with no cropping or bars. On-screen controls remain movable.
- **Orientation setting**: Choose auto, landscape, or portrait as the default. Auto rotates with the device sensor even when Android's rotation lock is on.

## Project structure

```
lib/
  main.dart                  # App entry point
  audio/nes_audio.dart       # Audio streaming (SoLoud)
  data/
    games.dart               # Game catalog and page cover mapping
    feedback_api.dart        # Feedback endpoint integration
    control_settings.dart    # Persisted control preferences/layout
  nes/                       # NES emulator core (CPU, PPU, APU, bus, cartridge, mappers)
  screens/
    page_screen.dart         # Game selection menu (landing screen)
    emulator_screen.dart     # Emulator view and on-screen controls
    control_settings_screen.dart
assets/
  branding/                  # App logo
  Page 01/ ... Page 15/      # ROM files and page cover images
```

## Requirements

- [Flutter](https://flutter.dev/) SDK (Dart SDK constraint: `^3.13.7`, per `pubspec.yaml`)
- A supported Flutter target platform (Android, iOS, Linux, macOS, Windows, or web)

## Getting started

1. Install Flutter and set up a target device/emulator.
2. Fetch dependencies:
   ```bash
   flutter pub get
   ```
3. Run the app:
   ```bash
   flutter run
   ```

### Build examples

```bash
flutter build apk        # Android
flutter build ios        # iOS
flutter build linux      # Linux desktop
flutter build web        # Web
```

## Controls (in-game)

- **Touch**: Use the on-screen D-pad/buttons. Tap the screen to show/hide controls when visibility is set to auto-hide or hidden.
- **Move controls**: Open the tune/settings icon in the emulator, choose "Move controls", then drag groups into place.
- **Reset**: Use the refresh icon to reset the current game.
- **Exit**: Press back once for a prompt, press back again to exit (or long-press the back icon).

## Changelog

See [CHANGELOG.md](CHANGELOG.md) for release notes.

### v0.1.0 (2026-12-06)
- Initial NES300 Flutter app release.
- Game library browser with 15 pages / 150 bundled game entries.
- Built-in Dart NES emulator (CPU, PPU, APU, bus, cartridge, mappers).
- On-screen controls, turbo buttons, control visibility/layout settings.
- Keyboard support and in-game audio via `flutter_soloud`.

## Credits

- **Giang Phạm** — resources (games) source / provider of the bundled game resources used in this project.
- Project repository: [RyannKim327/nes-300](https://github.com/RyannKim327/nes-300).

## Licenses and copyright notices

### Project license

This project's source code is licensed under the **MIT License**. See [LICENSE](LICENSE).

### Game licenses / copyrights (original distributors and rights holders)

The NES ROMs and related cover/page assets bundled in `assets/Page 01`–`assets/Page 15` are classic NES titles. **Each included game is copyrighted and/or licensed by its original publisher, distributor, and/or rights holder** (for example, Nintendo and the original third-party NES-era publishers/distributors). This includes, without limitation, the game software (ROMs), titles, characters, names, graphics, audio, and associated trademarks.

- This project does **not** claim ownership of any bundled game or game asset.
- This project is **not affiliated with, endorsed by, or licensed by** Nintendo or any original game publisher/distributor/rights holder.
- No separate per-game license text files were found in the bundled asset directories; ownership and licensing remain with the original rights holders.
- The bundled materials are included as part of the project resources. Users/redistributors are responsible for ensuring they have the rights/permissions required for their use and distribution.

### Third-party software licenses

This app uses open-source Flutter/Dart packages (including `flutter_soloud`, `shared_preferences`, `bluetooth_low_energy`, `fluttertoast`, and Flutter SDK packages). Those dependencies are distributed under their own respective licenses; see each package's license on [pub.dev](https://pub.dev/) for details.
