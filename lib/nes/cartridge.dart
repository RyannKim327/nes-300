import 'dart:math';
import 'dart:typed_data';

import 'mappers.dart';

class Cartridge {
  Cartridge._({
    required this.name,
    required this.prg,
    required this.chr,
    required this.chrRam,
    required this.fourScreen,
    required this.battery,
    required this.mapperNumber,
    required this.mapper,
  });

  final String name;
  final Uint8List prg;
  final Uint8List chr;
  final bool chrRam;
  final bool fourScreen;
  final bool battery;
  final int mapperNumber;
  final Mapper mapper;

  final Uint8List prgRam = Uint8List(0x2000);

  factory Cartridge.fromBytes(Uint8List data, {String name = 'ROM'}) {
    if (data.length < 16 ||
        data[0] != 0x4E ||
        data[1] != 0x45 ||
        data[2] != 0x53 ||
        data[3] != 0x1A) {
      throw const FormatException('Not a valid iNES ROM');
    }

    final flags6 = data[6];
    final flags7 = data[7];
    final trainer = (flags6 & 0x04) != 0;
    final offset = 16 + (trainer ? 512 : 0);

    var prgSize = data[4] * 0x4000;
    var chrSize = data[5] * 0x2000;

    final available = max(0, data.length - offset);
    prgSize = min(prgSize, available);
    if (prgSize + chrSize > available) {
      chrSize = max(0, available - prgSize);
    }

    final prg = _take(data, offset, prgSize);
    final chrRam = chrSize == 0;
    final chr = chrRam
        ? Uint8List(0x2000)
        : _take(data, offset + prgSize, chrSize);
    final fourScreen = (flags6 & 0x08) != 0;
    final mirroring = (flags6 & 0x01) != 0 ? mirrorVertical : mirrorHorizontal;
    final isNes2 = (flags7 & 0x0C) == 0x08;
    var dirtyHeader = false;
    if (!isNes2) {
      for (var i = 8; i < 16; i++) {
        if (data[i] != 0) {
          dirtyHeader = true;
          break;
        }
      }
    }
    final mapperNumber = dirtyHeader
        ? (flags6 >> 4)
        : ((flags7 & 0xF0) | (flags6 >> 4));

    final mapper = createMapper(
      mapperNumber,
      prg: prg,
      chr: chr,
      chrRam: chrRam,
      fourScreen: fourScreen,
      mirroring: mirroring,
    );

    return Cartridge._(
      name: name,
      prg: prg,
      chr: chr,
      chrRam: chrRam,
      fourScreen: fourScreen,
      battery: (flags6 & 0x02) != 0,
      mapperNumber: mapperNumber,
      mapper: mapper,
    );
  }

  static Uint8List _take(Uint8List source, int start, int length) {
    final result = Uint8List(length);
    if (start < source.length && length > 0) {
      final count = min(length, source.length - start);
      result.setRange(0, count, source, start);
    }
    return result;
  }

  int get mirroring => mapper.mirroring;

  int readPrg(int addr) => mapper.readPrg(addr);

  int readChr(int addr) => mapper.readChr(addr);

  void writeChr(int addr, int value) => mapper.writeChr(addr, value);

  int readCpu(int addr) {
    if (addr >= 0x6000 && addr < 0x8000) {
      return prgRam[addr & 0x1FFF];
    }
    return mapper.readCpu(addr);
  }

  void writeCpu(int addr, int value) {
    if (addr >= 0x6000 && addr < 0x8000) {
      prgRam[addr & 0x1FFF] = value;
    }
    mapper.writeCpu(addr, value);
  }

  void cpuCycle(int cycles) => mapper.cpuCycle(cycles);

  void scanline() => mapper.scanline();

  bool get irq => mapper.irq;

  void reset() {
    prgRam.fillRange(0, prgRam.length, 0);
    mapper.reset();
  }
}
