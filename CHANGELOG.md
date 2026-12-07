# Changelog

All notable changes to this project will be documented in this file.

## Unreleased

### Changed
- The app now opens directly on the page 1 game selection instead of the page list.

### Added
- Feedback dialog with username and message fields, accessible from the game menu and control settings.
- Settings shortcut on the game selection screen.
- Adjustable gaps between A/B, SELECT/START, and turbo A/B buttons.

## v0.1.0 - 2026-12-06

### Added
- Initial NES300 Flutter app release.
- NES game library browser with 15 pages and 150 bundled game entries.
- Built-in Dart NES emulator (CPU, PPU, APU, bus, cartridge, and mapper support).
- Emulator screen with on-screen touch controls (D-pad/cross or analog, A/B, SELECT/START).
- Optional turbo A/B controls.
- Control settings: visibility modes (show, auto hide, hidden), D-pad style, and draggable/savable control layout.
- Keyboard input support for desktop/web gameplay.
- In-game audio output via `flutter_soloud`.
- Project documentation, credits, and license.
