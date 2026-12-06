import 'dart:math' as math;
import 'dart:typed_data';

import 'cartridge.dart';
import 'mappers.dart';

const List<int> _fceuxPalette = [
  0x747474,
  0x24188C,
  0x0000A8,
  0x44009C,
  0x8C0074,
  0xA80010,
  0xA40000,
  0x7C0800,
  0x402C00,
  0x004400,
  0x005000,
  0x003C14,
  0x183C5C,
  0x000000,
  0x000000,
  0x000000,
  0xBCBCBC,
  0x0070EC,
  0x2038EC,
  0x8000F0,
  0xBC00BC,
  0xE40058,
  0xD82800,
  0xC84C0C,
  0x887000,
  0x009400,
  0x00A800,
  0x009038,
  0x008088,
  0x000000,
  0x000000,
  0x000000,
  0xFCFCFC,
  0x3CBCFC,
  0x5C94FC,
  0xCC88FC,
  0xF478FC,
  0xFC74B4,
  0xFC7460,
  0xFC9838,
  0xF0BC3C,
  0x80D010,
  0x4CDC48,
  0x58F898,
  0x00E8D8,
  0x787878,
  0x000000,
  0x000000,
  0xFCFCFC,
  0xA8E4FC,
  0xC4D4FC,
  0xD4C8FC,
  0xFCC4FC,
  0xFCC4D8,
  0xFCBCB0,
  0xFCD8A8,
  0xFCE4A0,
  0xE0FCA0,
  0xA8F0BC,
  0xB0FCCC,
  0x9CFCF0,
  0xC4C4C4,
  0x000000,
  0x000000,
];

class Ppu {
  Ppu(this.cart)
    : vram = Uint8List(cart.fourScreen ? 0x1000 : 0x800),
      _paletteRgba = _buildPaletteRgba();

  final Cartridge cart;
  final Uint8List vram;
  final Uint8List framebuffer = Uint8List(256 * 240 * 4);
  final Uint8List oam = Uint8List(256);
  final Uint8List palette = Uint8List(32);
  final Uint8List _paletteRgba;

  final Uint8List _low = Uint8List(33);
  final Uint8List _high = Uint8List(33);
  final Uint8List _attrPalette = Uint8List(33);
  final Uint8List _bgPixels = Uint8List(256);
  final Uint8List _spritePixels = Uint8List(256);
  final Uint8List _spritePalette = Uint8List(256);
  final Uint8List _spriteBehind = Uint8List(256);

  int ctrl = 0;
  int mask = 0;
  int status = 0;
  int oamAddr = 0;
  int v = 0;
  int t = 0;
  int fineX = 0;
  int writeToggle = 0;
  int readBuffer = 0;
  int openBus = 0;

  int scanline = 0;
  int cycle = 0;
  int frame = 0;
  int totalCycles = 0;
  int nmiSetCycle = 0;
  bool nmi = false;

  int _sprite0HitX = -1;

  static Uint8List _buildPaletteRgba() {
    final bytes = Uint8List(512 * 4);
    for (var emphasis = 0; emphasis < 8; emphasis++) {
      for (var i = 0; i < 64; i++) {
        final entry = (emphasis << 6) | i;
        final base = _fceuxPalette[i];
        var r = (base >> 16) & 0xFF;
        var g = (base >> 8) & 0xFF;
        var b = base & 0xFF;
        if (emphasis != 0) {
          final deemphasized = _applyDeemphasis(entry);
          r = _scaleChannel(r, deemphasized[0], deemphasized[3]);
          g = _scaleChannel(g, deemphasized[1], deemphasized[4]);
          b = _scaleChannel(b, deemphasized[2], deemphasized[5]);
        }
        final offset = entry * 4;
        bytes[offset] = r;
        bytes[offset + 1] = g;
        bytes[offset + 2] = b;
        bytes[offset + 3] = 0xFF;
      }
    }
    return bytes;
  }

  static int _scaleChannel(int value, int channel, int base) {
    if (base == 0) return value;
    return _clamp255((value * channel / base).toInt());
  }

  static List<int> _applyDeemphasis(int entry) {
    const levels = <double>[
      0.350,
      0.518,
      0.962,
      1.550,
      1.094,
      1.506,
      1.962,
      1.962,
    ];
    const black = 0.518;
    const white = 1.962;
    const attenuation = 0.746;

    final color = entry & 0x0F;
    final level = color < 0x0E ? (entry >> 4) & 3 : 1;
    final low = levels[level + (color == 0 ? 4 : 0)];
    final high = levels[level + (color < 0x0D ? 4 : 0)];

    var baseR = 0;
    var baseG = 0;
    var baseB = 0;
    var outR = 0;
    var outG = 0;
    var outB = 0;

    for (var pass = 0; pass < 2; pass++) {
      var y = 0.0;
      var i = 0.0;
      var q = 0.0;
      for (var p = 0; p < 12; p++) {
        var spot = _wave(p, color) != 0 ? high : low;
        if (pass == 1 &&
            (((entry & 0x40) != 0 && _wave(p, 12) != 0) ||
                ((entry & 0x80) != 0 && _wave(p, 4) != 0) ||
                ((entry & 0x100) != 0 && _wave(p, 8) != 0))) {
          spot *= attenuation;
        }
        final v = (spot - black) / (white - black) / 12.0;
        y += v;
        i += v * math.cos(math.pi * p / 6);
        q += v * math.sin(math.pi * p / 6);
      }

      final r = _clamp255(
        (255 * _gammaFix(y + 0.946882 * i + 0.623557 * q)).toInt(),
      );
      final g = _clamp255(
        (255 * _gammaFix(y - 0.274788 * i - 0.635691 * q)).toInt(),
      );
      final b = _clamp255(
        (255 * _gammaFix(y - 1.108545 * i + 1.709007 * q)).toInt(),
      );
      if (pass == 0) {
        baseR = r;
        baseG = g;
        baseB = b;
      } else {
        outR = r;
        outG = g;
        outB = b;
      }
    }

    return [outR, outG, outB, baseR, baseG, baseB];
  }

  static int _wave(int p, int color) => (color + p + 8) % 12 < 6 ? 1 : 0;

  static double _gammaFix(double value) {
    if (value < 0) return 0;
    return math.pow(value, 2.2 / 1.8).toDouble();
  }

  static int _clamp255(int value) {
    if (value < 0) return 0;
    if (value > 255) return 255;
    return value;
  }

  void reset() {
    ctrl = 0;
    mask = 0;
    status = 0;
    oamAddr = 0;
    v = 0;
    t = 0;
    fineX = 0;
    writeToggle = 0;
    readBuffer = 0;
    openBus = 0;
    scanline = 0;
    cycle = 0;
    frame = 0;
    totalCycles = 0;
    nmiSetCycle = 0;
    nmi = false;
    _sprite0HitX = -1;
    oam.fillRange(0, oam.length, 0);
    palette.fillRange(0, palette.length, 0);
    vram.fillRange(0, vram.length, 0);
    framebuffer.fillRange(0, framebuffer.length, 0);
  }

  int _paletteIndex(int addr) {
    var index = addr & 0x1F;
    if ((index & 0x13) == 0x10) index &= ~0x10;
    return index;
  }

  int _nametableIndex(int addr) {
    final a = addr & 0x0FFF;
    if (cart.fourScreen) return a;
    final offset = a & 0x3FF;
    final table = (a >> 10) & 0x03;
    int page;
    switch (cart.mirroring) {
      case mirrorVertical:
        page = table & 1;
        break;
      case mirrorHorizontal:
        page = (table >> 1) & 1;
        break;
      case mirrorSingle1:
        page = 1;
        break;
      default:
        page = 0;
    }
    return page * 0x400 + offset;
  }

  int readVram(int addr) {
    final a = addr & 0x3FFF;
    if (a < 0x2000) return cart.readChr(a);
    if (a < 0x3F00) {
      var nametableAddr = a;
      if (nametableAddr >= 0x3000) nametableAddr -= 0x1000;
      return vram[_nametableIndex(nametableAddr)];
    }
    return palette[_paletteIndex(a)] & 0x3F;
  }

  void writeVram(int addr, int value) {
    final a = addr & 0x3FFF;
    if (a < 0x2000) {
      cart.writeChr(a, value);
      return;
    }
    if (a < 0x3F00) {
      var nametableAddr = a;
      if (nametableAddr >= 0x3000) nametableAddr -= 0x1000;
      vram[_nametableIndex(nametableAddr)] = value;
      return;
    }
    palette[_paletteIndex(a)] = value & 0x3F;
  }

  int readRegister(int reg) {
    switch (reg & 7) {
      case 2:
        final result = (status & 0xE0) | (openBus & 0x1F);
        status &= ~0x80;
        writeToggle = 0;
        openBus = result;
        return result;
      case 4:
        final value = oam[oamAddr & 0xFF];
        openBus = value;
        return value;
      case 7:
        var value = readBuffer;
        final address = v & 0x3FFF;
        if (address >= 0x3F00) {
          value = palette[_paletteIndex(address)] & 0x3F;
          readBuffer = readVram(address - 0x1000);
        } else {
          readBuffer = readVram(address);
        }
        v = (v + ((ctrl & 0x04) != 0 ? 32 : 1)) & 0x7FFF;
        openBus = value;
        return value;
      default:
        return openBus;
    }
  }

  void writeRegister(int reg, int value) {
    switch (reg & 7) {
      case 0:
        final enablingNmi = (value & 0x80) != 0 && (ctrl & 0x80) == 0;
        ctrl = value;
        t = (t & 0xF3FF) | ((value & 0x03) << 10);
        if (enablingNmi && (status & 0x80) != 0) {
          nmi = true;
          nmiSetCycle = totalCycles;
        }
        break;
      case 1:
        mask = value;
        break;
      case 3:
        oamAddr = value;
        break;
      case 4:
        oam[oamAddr & 0xFF] = value;
        oamAddr = (oamAddr + 1) & 0xFF;
        break;
      case 5:
        if (writeToggle == 0) {
          t = (t & 0x7FE0) | (value >> 3);
          fineX = value & 0x07;
          writeToggle = 1;
        } else {
          t = (t & 0x0C1F) | ((value & 0x07) << 12) | ((value & 0xF8) << 2);
          writeToggle = 0;
        }
        break;
      case 6:
        if (writeToggle == 0) {
          t = (t & 0x00FF) | ((value & 0x3F) << 8);
          writeToggle = 1;
        } else {
          t = (t & 0xFF00) | value;
          v = t;
          writeToggle = 0;
        }
        break;
      case 7:
        writeVram(v, value);
        v = (v + ((ctrl & 0x04) != 0 ? 32 : 1)) & 0x7FFF;
        break;
    }
    openBus = value;
  }

  void step(int ppuCycles) {
    for (var i = 0; i < ppuCycles; i++) {
      _tick();
    }
  }

  void _tick() {
    totalCycles++;
    if (scanline == 241 && cycle == 1) {
      status |= 0x80;
      if ((ctrl & 0x80) != 0) {
        nmi = true;
        nmiSetCycle = totalCycles;
      }
    }
    if (scanline == 261 && cycle == 1) {
      status &= ~0xE0;
      writeToggle = 0;
    }
    if (scanline < 240 && cycle == 0) {
      _renderScanline(scanline);
      if (_sprite0HitX >= 0 && _sprite0HitX < cycle) {
        _sprite0HitX = 1;
      }
    }
    if (scanline < 240 && cycle == _sprite0HitX) {
      status |= 0x40;
    }
    final rendering = (mask & 0x18) != 0;
    if (rendering && (scanline < 240 || scanline == 261) && cycle == 256) {
      _incrementY();
    }
    if (rendering && (scanline < 240 || scanline == 261) && cycle == 257) {
      _copyHorizontal();
    }
    if (rendering && scanline == 261 && cycle == 280) {
      _copyVertical();
    }
    if ((scanline < 240 || scanline == 261) &&
        cycle == 260 &&
        (mask & 0x18) != 0) {
      cart.scanline();
    }

    cycle++;
    if (cycle >= 341) {
      cycle = 0;
      scanline++;
      if (scanline >= 262) {
        scanline = 0;
        frame++;
      }
    }
  }

  void _incrementY() {
    if ((v & 0x7000) != 0x7000) {
      v = (v + 0x1000) & 0x7FFF;
      return;
    }
    v &= ~0x7000;
    var y = (v >> 5) & 0x1F;
    if (y == 29) {
      y = 0;
      v ^= 0x0800;
    } else if (y == 31) {
      y = 0;
    } else {
      y++;
    }
    v = (v & ~0x03E0) | (y << 5);
  }

  void _copyHorizontal() {
    v = (v & ~0x041F) | (t & 0x041F);
  }

  void _copyVertical() {
    v = (v & ~0x7BE0) | (t & 0x7BE0);
  }

  int _backgroundColor(int index) {
    var color = index & 0x3F;
    if ((mask & 0x01) != 0) color &= 0x30;
    return color;
  }

  void _writePixel(int x, int y, int colorIndex) {
    final color = _backgroundColor(colorIndex);
    final emphasis = ((mask >> 5) & 0x07) << 6;
    final source = (emphasis | color) * 4;
    final target = (y * 256 + x) * 4;
    framebuffer[target] = _paletteRgba[source];
    framebuffer[target + 1] = _paletteRgba[source + 1];
    framebuffer[target + 2] = _paletteRgba[source + 2];
    framebuffer[target + 3] = 0xFF;
  }

  void _fillLine(int y, int colorIndex) {
    final color = _backgroundColor(colorIndex);
    final emphasis = ((mask >> 5) & 0x07) << 6;
    final source = (emphasis | color) * 4;
    final r = _paletteRgba[source];
    final g = _paletteRgba[source + 1];
    final b = _paletteRgba[source + 2];
    var target = y * 256 * 4;
    for (var x = 0; x < 256; x++) {
      framebuffer[target++] = r;
      framebuffer[target++] = g;
      framebuffer[target++] = b;
      framebuffer[target++] = 0xFF;
    }
  }

  void _renderScanline(int y) {
    _sprite0HitX = -1;
    final backdrop = palette[0] & 0x3F;
    final showBg = (mask & 0x08) != 0;
    final showSprites = (mask & 0x10) != 0;
    final leftBg = (mask & 0x02) != 0;
    final leftSprites = (mask & 0x04) != 0;

    if (!showBg && !showSprites) {
      _fillLine(y, backdrop);
      _bgPixels.fillRange(0, 256, 0);
      return;
    }

    if (showBg) {
      final fineY = (v >> 12) & 0x07;
      final table = (v >> 10) & 0x03;
      final coarseX0 = v & 0x1F;
      final coarseY = (v >> 5) & 0x1F;
      final bgTable = (ctrl & 0x10) != 0 ? 0x1000 : 0x0000;

      for (var i = 0; i < 33; i++) {
        var cx = coarseX0 + i;
        var nt = table;
        while (cx >= 32) {
          cx -= 32;
          nt ^= 1;
        }
        final tileAddr = 0x2000 + (nt * 0x400) + (coarseY * 32) + cx;
        final tile = readVram(tileAddr);
        final attrAddr =
            0x2000 + (nt * 0x400) + 0x3C0 + ((coarseY >> 2) * 8) + (cx >> 2);
        final attr = readVram(attrAddr);
        final shift = ((coarseY & 2) << 1) | (cx & 2);
        _attrPalette[i] = (attr >> shift) & 0x03;
        final patternAddr = bgTable + (tile * 16) + fineY;
        _low[i] = readVram(patternAddr);
        _high[i] = readVram(patternAddr + 8);
      }

      for (var x = 0; x < 256; x++) {
        if (x < 8 && !leftBg) {
          _bgPixels[x] = 0;
          _writePixel(x, y, backdrop);
          continue;
        }
        final sx = x + fineX;
        final tileIndex = sx >> 3;
        final bit = 7 - (sx & 7);
        final pixel =
            ((_low[tileIndex] >> bit) & 1) |
            (((_high[tileIndex] >> bit) & 1) << 1);
        _bgPixels[x] = pixel;
        if (pixel == 0) {
          _writePixel(x, y, backdrop);
        } else {
          final colorIndex = palette[_attrPalette[tileIndex] * 4 + pixel];
          _writePixel(x, y, colorIndex);
        }
      }
    } else {
      _bgPixels.fillRange(0, 256, 0);
      _fillLine(y, backdrop);
    }

    if (!showSprites) return;

    _spritePixels.fillRange(0, 256, 0);
    _spritePalette.fillRange(0, 256, 0);
    _spriteBehind.fillRange(0, 256, 0);

    final height = (ctrl & 0x20) != 0 ? 16 : 8;
    var rendered = 0;

    for (var i = 0; i < 64; i++) {
      final spriteY = oam[i * 4] + 1;
      if (spriteY >= 240) continue;
      if (y < spriteY || y >= spriteY + height) continue;
      if (rendered >= 8) {
        status |= 0x20;
        break;
      }
      rendered++;

      var row = y - spriteY;
      final attr = oam[i * 4 + 2];
      final tile = oam[i * 4 + 1];
      final flipH = (attr & 0x40) != 0;
      final flipV = (attr & 0x80) != 0;
      if (flipV) row = height - 1 - row;

      int patternBase;
      int tileIndex;
      if (height == 16) {
        patternBase = (tile & 1) != 0 ? 0x1000 : 0x0000;
        tileIndex = (tile & 0xFE) + (row >> 3);
      } else {
        patternBase = (ctrl & 0x08) != 0 ? 0x1000 : 0x0000;
        tileIndex = tile;
      }
      final patternAddr = patternBase + (tileIndex * 16) + (row & 7);
      final low = readVram(patternAddr);
      final high = readVram(patternAddr + 8);
      final spriteX = oam[i * 4 + 3];
      final behind = (attr & 0x20) != 0;

      for (var px = 0; px < 8; px++) {
        final x = spriteX + px;
        if (x >= 256) break;
        if (x < 8 && !leftSprites) continue;
        final bit = flipH ? px : 7 - px;
        final pixel = ((low >> bit) & 1) | (((high >> bit) & 1) << 1);
        if (pixel == 0) continue;
        if (_spritePixels[x] == 0) {
          _spritePixels[x] = pixel;
          _spritePalette[x] = 0x10 + (attr & 0x03) * 4 + pixel;
          _spriteBehind[x] = behind ? 1 : 0;
        }
        if (i == 0 &&
            _sprite0HitX < 0 &&
            x < 255 &&
            _bgPixels[x] != 0 &&
            !(x < 8 && (!leftBg || !leftSprites))) {
          _sprite0HitX = x < 1 ? 1 : x;
        }
      }
    }

    for (var x = 0; x < 256; x++) {
      if (_spritePixels[x] == 0) continue;
      if (_bgPixels[x] != 0 && _spriteBehind[x] != 0) continue;
      _writePixel(x, y, palette[_spritePalette[x]]);
    }
  }
}
