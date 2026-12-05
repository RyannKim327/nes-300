import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:game300/data/games.dart';
import 'package:game300/nes/cartridge.dart';
import 'package:game300/nes/nes.dart';

void main() {
  test('all 150 ROMs parse', () {
    expect(games, hasLength(150));
    for (final game in games) {
      final bytes = File(game.asset).readAsBytesSync();
      final cartridge = Cartridge.fromBytes(
        Uint8List.fromList(bytes),
        name: game.title,
      );
      expect(cartridge.prg, isNotEmpty, reason: game.title);
      expect(cartridge.chr, isNotEmpty, reason: game.title);
    }
  });

  test('forced blank keeps VRAM address stable across scanlines', () {
    final game = games.firstWhere((g) => g.asset.contains('Contra'));
    final bytes = File(game.asset).readAsBytesSync();
    final cartridge = Cartridge.fromBytes(
      Uint8List.fromList(bytes),
      name: game.title,
    );
    final nes = Nes(cartridge)..reset();
    final ppu = nes.bus.ppu;

    ppu.writeRegister(1, 0);
    ppu.writeRegister(6, 0x0C);
    ppu.writeRegister(6, 0xE0);
    ppu.writeRegister(5, 0);
    ppu.writeRegister(5, 0);

    ppu.step(341 * 262);

    expect(ppu.v, 0x0CE0);
    ppu.writeRegister(7, 0xAB);
    expect(cartridge.chr[0x0CE0], 0xAB);
  });

  test('each mapper runs frames', () {
    final tested = <int>{};
    for (final game in games) {
      final bytes = File(game.asset).readAsBytesSync();
      final cartridge = Cartridge.fromBytes(
        Uint8List.fromList(bytes),
        name: game.title,
      );
      if (!tested.add(cartridge.mapperNumber)) continue;
      final nes = Nes(cartridge)..reset();
      for (var frame = 0; frame < 2; frame++) {
        nes.runFrame();
      }
      expect(
        nes.bus.ppu.framebuffer,
        isNotEmpty,
        reason: 'mapper ${cartridge.mapperNumber} / ${game.title}',
      );
    }
    expect(tested, containsAll([0, 2, 3, 64, 65, 66, 67, 79, 87, 113, 130]));
  });
}
