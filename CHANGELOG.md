# Changelog

All notable changes to this project will be documented in this file.

## v0.1.2 - 2026-12-20

### Changed
- The app now opens directly on the page 1 game selection instead of the page list.
- The game menu and emulator share a fixed 256x240 base screen. The background image and game list use the same base resolution, are shown in full (contain, no crop or stretch) and are scaled together in portrait and landscape. On-screen controls stay draggable in both orientations.
- Menu backgrounds are resampled from the full source artwork to exact 256x240 assets, so the entire image fills the base with no cropping, bars or shifted layout.
- The emulator now presents the full 256x240 PPU frame instead of cropping to 256x224.
- On-screen control layout (positions, sizes, and button gaps) is now saved separately for portrait and landscape.
- Added extra top margin for the video/base frame in portrait mode.
- Feedback action in settings is placed near the Reset layout control.

### Added
- Default screen orientation setting (auto, landscape, portrait). Auto follows the device sensor even when the device rotation lock is enabled on Android.
- Feedback dialog with username and message fields, accessible from the game menu and control settings.
- Settings shortcut on the game selection screen.
- Adjustable gaps between A/B, SELECT/START, and turbo A/B buttons.
- Control layout editing (drag/pinch) is also available on the game selection screen; when layout editing is active and turbo is enabled, turbo buttons are shown for placement.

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
