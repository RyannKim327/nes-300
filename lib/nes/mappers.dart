import 'dart:typed_data';

const int mirrorHorizontal = 0;
const int mirrorVertical = 1;
const int mirrorSingle0 = 2;
const int mirrorSingle1 = 3;

abstract class Mapper {
  Mapper({
    required this.prg,
    required this.chr,
    required this.chrRam,
    required this.fourScreen,
    required int initialMirroring,
  }) : mirroring = initialMirroring;

  final Uint8List prg;
  final Uint8List chr;
  final bool chrRam;
  final bool fourScreen;
  int mirroring;

  int get number;
  String get name;

  int readPrg(int addr);
  int readChr(int addr);

  void writeChr(int addr, int value) {
    if (chrRam && chr.isNotEmpty) {
      chr[addr % chr.length] = value;
    }
  }

  int readCpu(int addr) => 0xFF;
  void writeCpu(int addr, int value) {}
  void cpuCycle(int cycles) {}
  void scanline() {}
  bool get irq => false;
  void reset() {}

  int prgFirstBank(int addr) => prg[((addr & 0x7FFF) % prg.length)];
  int chrFixed(int addr) => chr[addr % chr.length];
}

Mapper createMapper(
  int number, {
  required Uint8List prg,
  required Uint8List chr,
  required bool chrRam,
  required bool fourScreen,
  required int mirroring,
}) {
  switch (number) {
    case 1:
      return Mapper1(
        prg: prg,
        chr: chr,
        chrRam: chrRam,
        fourScreen: fourScreen,
        initialMirroring: mirroring,
      );
    case 2:
      return Mapper2(
        prg: prg,
        chr: chr,
        chrRam: chrRam,
        fourScreen: fourScreen,
        initialMirroring: mirroring,
      );
    case 3:
      return Mapper3(
        prg: prg,
        chr: chr,
        chrRam: chrRam,
        fourScreen: fourScreen,
        initialMirroring: mirroring,
      );
    case 64:
      return Mapper64(
        prg: prg,
        chr: chr,
        chrRam: chrRam,
        fourScreen: fourScreen,
        initialMirroring: mirroring,
      );
    case 65:
      return Mapper65(
        prg: prg,
        chr: chr,
        chrRam: chrRam,
        fourScreen: fourScreen,
        initialMirroring: mirroring,
      );
    case 66:
      return Mapper66(
        prg: prg,
        chr: chr,
        chrRam: chrRam,
        fourScreen: fourScreen,
        initialMirroring: mirroring,
      );
    case 67:
      return Mapper67(
        prg: prg,
        chr: chr,
        chrRam: chrRam,
        fourScreen: fourScreen,
        initialMirroring: mirroring,
      );
    case 79:
      return Mapper79(
        prg: prg,
        chr: chr,
        chrRam: chrRam,
        fourScreen: fourScreen,
        initialMirroring: mirroring,
      );
    case 87:
      return Mapper87(
        prg: prg,
        chr: chr,
        chrRam: chrRam,
        fourScreen: fourScreen,
        initialMirroring: mirroring,
      );
    case 113:
      return Mapper113(
        prg: prg,
        chr: chr,
        chrRam: chrRam,
        fourScreen: fourScreen,
        initialMirroring: mirroring,
      );
    case 130:
      return Mapper130(
        prg: prg,
        chr: chr,
        chrRam: chrRam,
        fourScreen: fourScreen,
        initialMirroring: mirroring,
      );
    default:
      return Mapper0(
        prg: prg,
        chr: chr,
        chrRam: chrRam,
        fourScreen: fourScreen,
        initialMirroring: mirroring,
      );
  }
}

class Mapper0 extends Mapper {
  Mapper0({
    required super.prg,
    required super.chr,
    required super.chrRam,
    required super.fourScreen,
    required super.initialMirroring,
  });

  @override
  int get number => 0;

  @override
  String get name => 'NROM';

  @override
  int readPrg(int addr) {
    final banks = prg.length ~/ 0x4000;
    var bank = (addr - 0x8000) ~/ 0x4000;
    if (banks <= 1) bank = 0;
    return prg[((bank % banks) * 0x4000) + (addr & 0x3FFF)];
  }

  @override
  int readChr(int addr) => chr[addr % chr.length];
}

class Mapper1 extends Mapper {
  Mapper1({
    required super.prg,
    required super.chr,
    required super.chrRam,
    required super.fourScreen,
    required super.initialMirroring,
  });

  int shiftRegister = 0x10;
  int control = 0x0C;
  int chrBank0 = 0;
  int chrBank1 = 0;
  int prgBank = 0;

  @override
  int get number => 1;

  @override
  String get name => 'MMC1';

  @override
  int readPrg(int addr) {
    final banks16 = prg.length ~/ 0x4000;
    if (banks16 <= 1) {
      return prg[addr & 0x3FFF];
    }
    final mode = (control >> 2) & 0x03;
    int bank;
    if (mode == 0 || mode == 1) {
      final base = prgBank & 0x0E;
      bank = addr < 0xC000 ? base : base + 1;
    } else if (mode == 2) {
      bank = addr < 0xC000 ? 0 : (prgBank & 0x0F);
    } else {
      bank = addr < 0xC000 ? (prgBank & 0x0F) : (banks16 - 1);
    }
    return prg[((bank % banks16) * 0x4000) + (addr & 0x3FFF)];
  }

  int _chrOffset(int addr) {
    final banks4 = chr.length ~/ 0x1000;
    final a = addr & 0x1FFF;
    int bank;
    if ((control & 0x10) == 0) {
      final base = chrBank0 & 0x1E;
      bank = a < 0x1000 ? base : base + 1;
    } else {
      bank = a < 0x1000 ? chrBank0 : chrBank1;
    }
    return ((bank % banks4) * 0x1000) + (a & 0x0FFF);
  }

  @override
  int readChr(int addr) => chr[_chrOffset(addr)];

  @override
  void writeChr(int addr, int value) {
    if (chrRam && chr.isNotEmpty) {
      chr[_chrOffset(addr)] = value;
    }
  }

  @override
  void writeCpu(int addr, int value) {
    if (addr < 0x8000) return;
    if ((value & 0x80) != 0) {
      shiftRegister = 0x10;
      control |= 0x0C;
      return;
    }
    final complete = (shiftRegister & 1) != 0;
    shiftRegister = (shiftRegister >> 1) | ((value & 1) << 4);
    if (!complete) return;

    final regValue = shiftRegister & 0x1F;
    shiftRegister = 0x10;
    switch ((addr >> 13) & 0x03) {
      case 0:
        control = regValue;
        switch (control & 0x03) {
          case 0:
            mirroring = mirrorSingle0;
            break;
          case 1:
            mirroring = mirrorSingle1;
            break;
          case 2:
            mirroring = mirrorVertical;
            break;
          case 3:
            mirroring = mirrorHorizontal;
            break;
        }
        break;
      case 1:
        chrBank0 = regValue;
        break;
      case 2:
        chrBank1 = regValue;
        break;
      case 3:
        prgBank = regValue;
        break;
    }
  }

  @override
  void reset() {
    shiftRegister = 0x10;
    control = 0x0C;
    chrBank0 = 0;
    chrBank1 = 0;
    prgBank = 0;
  }
}

class Mapper2 extends Mapper {
  Mapper2({
    required super.prg,
    required super.chr,
    required super.chrRam,
    required super.fourScreen,
    required super.initialMirroring,
  });

  int bank = 0;

  @override
  int get number => 2;

  @override
  String get name => 'UxROM';

  @override
  int readPrg(int addr) {
    final banks = prg.length ~/ 0x4000;
    if (addr < 0xC000) {
      return prg[((bank % banks) * 0x4000) + (addr & 0x3FFF)];
    }
    return prg[((banks - 1) * 0x4000) + (addr & 0x3FFF)];
  }

  @override
  int readChr(int addr) => chr[addr % chr.length];

  @override
  void writeCpu(int addr, int value) {
    if (addr >= 0x8000) bank = value;
  }
}

class Mapper3 extends Mapper {
  Mapper3({
    required super.prg,
    required super.chr,
    required super.chrRam,
    required super.fourScreen,
    required super.initialMirroring,
  });

  int bank = 0;

  @override
  int get number => 3;

  @override
  String get name => 'CNROM';

  @override
  int readPrg(int addr) {
    final banks = prg.length ~/ 0x4000;
    var b = (addr - 0x8000) ~/ 0x4000;
    if (banks <= 1) b = 0;
    return prg[((b % banks) * 0x4000) + (addr & 0x3FFF)];
  }

  @override
  int readChr(int addr) {
    final banks = chr.length ~/ 0x2000;
    return chr[((bank % banks) * 0x2000) + (addr & 0x1FFF)];
  }

  @override
  void writeCpu(int addr, int value) {
    if (addr >= 0x8000) bank = value;
  }
}

class Mapper66 extends Mapper {
  Mapper66({
    required super.prg,
    required super.chr,
    required super.chrRam,
    required super.fourScreen,
    required super.initialMirroring,
  });

  int prgBank = 0;
  int chrBank = 0;

  @override
  int get number => 66;

  @override
  String get name => 'GxROM';

  @override
  int readPrg(int addr) {
    final banks = prg.length ~/ 0x8000;
    return prg[((prgBank % banks) * 0x8000) + (addr & 0x7FFF)];
  }

  @override
  int readChr(int addr) {
    final banks = chr.length ~/ 0x2000;
    return chr[((chrBank % banks) * 0x2000) + (addr & 0x1FFF)];
  }

  @override
  void writeCpu(int addr, int value) {
    if (addr >= 0x8000) {
      prgBank = (value >> 4) & 0x03;
      chrBank = value & 0x03;
    }
  }
}

class Mapper67 extends Mapper {
  Mapper67({
    required super.prg,
    required super.chr,
    required super.chrRam,
    required super.fourScreen,
    required super.initialMirroring,
  });

  final List<int> chrBanks = [0, 0, 0, 0];
  int prgBank = 0;
  int irqCounter = 0;
  bool irqEnabled = false;
  bool irqPending = false;
  bool irqHigh = true;

  @override
  int get number => 67;

  @override
  String get name => 'Sunsoft-3';

  @override
  bool get irq => irqPending;

  @override
  int readPrg(int addr) {
    final banks = prg.length ~/ 0x4000;
    if (addr < 0xC000) {
      return prg[((prgBank % banks) * 0x4000) + (addr & 0x3FFF)];
    }
    return prg[((banks - 1) * 0x4000) + (addr & 0x3FFF)];
  }

  @override
  int readChr(int addr) {
    final banks = chr.length ~/ 0x800;
    final b = chrBanks[(addr >> 11) & 3];
    return chr[((b % banks) * 0x800) + (addr & 0x7FF)];
  }

  @override
  void cpuCycle(int cycles) {
    if (!irqEnabled) return;
    if (irqCounter <= cycles) {
      irqCounter = 0;
      irqPending = true;
      irqEnabled = false;
    } else {
      irqCounter -= cycles;
    }
  }

  @override
  void writeCpu(int addr, int value) {
    switch (addr & 0xF800) {
      case 0x8800:
        chrBanks[0] = value & 0x3F;
        break;
      case 0x9800:
        chrBanks[1] = value & 0x3F;
        break;
      case 0xA800:
        chrBanks[2] = value & 0x3F;
        break;
      case 0xB800:
        chrBanks[3] = value & 0x3F;
        break;
      case 0xC800:
        if (irqHigh) {
          irqCounter = (irqCounter & 0x00FF) | (value << 8);
        } else {
          irqCounter = (irqCounter & 0xFF00) | value;
        }
        irqHigh = !irqHigh;
        break;
      case 0xD800:
        irqEnabled = (value & 0x10) != 0;
        irqHigh = true;
        irqPending = false;
        break;
      case 0xE800:
        mirroring = value & 0x03;
        irqPending = false;
        break;
      case 0xF800:
        prgBank = value & 0x0F;
        irqPending = false;
        break;
    }
  }

  @override
  void reset() {
    chrBanks.fillRange(0, 4, 0);
    prgBank = 0;
    irqCounter = 0;
    irqEnabled = false;
    irqPending = false;
    irqHigh = true;
  }
}

class Mapper79 extends Mapper {
  Mapper79({
    required super.prg,
    required super.chr,
    required super.chrRam,
    required super.fourScreen,
    required super.initialMirroring,
  });

  int prgBank = 0;
  int chrBank = 0;

  @override
  int get number => 79;

  @override
  String get name => 'NINA-03/06';

  @override
  int readPrg(int addr) {
    if (prg.length <= 0x4000) {
      return prg[addr & 0x3FFF];
    }
    final banks = prg.length ~/ 0x8000;
    return prg[((prgBank % banks) * 0x8000) + (addr & 0x7FFF)];
  }

  @override
  int readChr(int addr) {
    final banks = chr.length ~/ 0x2000;
    return chr[((chrBank % banks) * 0x2000) + (addr & 0x1FFF)];
  }

  @override
  void writeCpu(int addr, int value) {
    if ((addr & 0xE100) == 0x4100) {
      chrBank = value & 0x07;
      prgBank = (value >> 3) & 0x01;
    }
  }
}

class Mapper87 extends Mapper {
  Mapper87({
    required super.prg,
    required super.chr,
    required super.chrRam,
    required super.fourScreen,
    required super.initialMirroring,
  });

  int chrBank = 0;

  @override
  int get number => 87;

  @override
  String get name => 'J87';

  @override
  int readPrg(int addr) {
    final banks = prg.length ~/ 0x4000;
    var b = (addr - 0x8000) ~/ 0x4000;
    if (banks <= 1) b = 0;
    return prg[((b % banks) * 0x4000) + (addr & 0x3FFF)];
  }

  @override
  int readChr(int addr) {
    final banks = chr.length ~/ 0x2000;
    return chr[((chrBank % banks) * 0x2000) + (addr & 0x1FFF)];
  }

  @override
  void writeCpu(int addr, int value) {
    if (addr >= 0x6000 && addr < 0x8000) {
      chrBank = ((value & 0x01) << 1) | ((value & 0x02) >> 1);
    }
  }
}

class Mapper113 extends Mapper {
  Mapper113({
    required super.prg,
    required super.chr,
    required super.chrRam,
    required super.fourScreen,
    required super.initialMirroring,
  });

  int prgBank = 0;
  int chrBank = 0;

  @override
  int get number => 113;

  @override
  String get name => 'HES NTD-8';

  @override
  int readPrg(int addr) {
    final banks = prg.length ~/ 0x8000;
    return prg[((prgBank % banks) * 0x8000) + (addr & 0x7FFF)];
  }

  @override
  int readChr(int addr) {
    final banks = chr.length ~/ 0x2000;
    return chr[((chrBank % banks) * 0x2000) + (addr & 0x1FFF)];
  }

  @override
  void writeCpu(int addr, int value) {
    if ((addr & 0xE100) == 0x4100) {
      mirroring = (value & 0x80) != 0 ? mirrorVertical : mirrorHorizontal;
      chrBank = (value & 0x07) | ((value & 0x40) >> 3);
      prgBank = (value >> 3) & 0x07;
    }
  }
}

class Mapper130 extends Mapper {
  Mapper130({
    required super.prg,
    required super.chr,
    required super.chrRam,
    required super.fourScreen,
    required super.initialMirroring,
  });

  int bank = 0;

  @override
  int get number => 130;

  @override
  String get name => 'UNL-130';

  @override
  int readPrg(int addr) {
    final banks = prg.length ~/ 0x8000;
    return prg[((bank % banks) * 0x8000) + (addr & 0x7FFF)];
  }

  @override
  int readChr(int addr) => chr[addr % chr.length];

  @override
  void writeCpu(int addr, int value) {
    if (addr >= 0x8000) bank = value & 0x03;
  }
}

class Mapper64 extends Mapper {
  Mapper64({
    required super.prg,
    required super.chr,
    required super.chrRam,
    required super.fourScreen,
    required super.initialMirroring,
  });

  final List<int> regs = List<int>.filled(16, 0);
  int bankSelect = 0;
  int irqLatch = 0;
  int irqCounter = 0;
  int irqPrescaler = 0;
  bool irqEnabled = false;
  bool irqPending = false;
  bool irqReload = false;
  bool irqCycleMode = false;

  @override
  int get number => 64;

  @override
  String get name => 'RAMBO-1';

  @override
  bool get irq => irqPending;

  int get _prgBanks => prg.length ~/ 0x2000;

  @override
  int readPrg(int addr) {
    final banks = _prgBanks;
    final last = banks - 1;
    int bank;
    if ((bankSelect & 0x40) == 0) {
      if (addr < 0xA000) {
        bank = regs[6];
      } else if (addr < 0xC000) {
        bank = regs[7];
      } else if (addr < 0xE000) {
        bank = regs[15];
      } else {
        bank = last;
      }
    } else {
      if (addr < 0xA000) {
        bank = regs[15];
      } else if (addr < 0xC000) {
        bank = regs[7];
      } else if (addr < 0xE000) {
        bank = regs[6];
      } else {
        bank = last;
      }
    }
    return prg[((bank % banks) * 0x2000) + (addr & 0x1FFF)];
  }

  @override
  int readChr(int addr) {
    final banks = chr.length ~/ 0x400;
    final a = addr & 0x1FFF;
    final inverted = (bankSelect & 0x80) != 0;
    final full = inverted;
    int bank;
    if (!inverted) {
      if (a < 0x400) {
        bank = full ? regs[0] : (regs[0] & 0xFE);
      } else if (a < 0x800) {
        bank = full ? regs[8] : ((regs[0] & 0xFE) | 1);
      } else if (a < 0xC00) {
        bank = full ? regs[1] : (regs[1] & 0xFE);
      } else if (a < 0x1000) {
        bank = full ? regs[9] : ((regs[1] & 0xFE) | 1);
      } else if (a < 0x1400) {
        bank = regs[2];
      } else if (a < 0x1800) {
        bank = regs[3];
      } else if (a < 0x1C00) {
        bank = regs[4];
      } else {
        bank = regs[5];
      }
    } else {
      if (a < 0x400) {
        bank = regs[2];
      } else if (a < 0x800) {
        bank = regs[3];
      } else if (a < 0xC00) {
        bank = regs[4];
      } else if (a < 0x1000) {
        bank = regs[5];
      } else if (a < 0x1400) {
        bank = full ? regs[0] : (regs[0] & 0xFE);
      } else if (a < 0x1800) {
        bank = full ? regs[8] : ((regs[0] & 0xFE) | 1);
      } else if (a < 0x1C00) {
        bank = full ? regs[1] : (regs[1] & 0xFE);
      } else {
        bank = full ? regs[9] : ((regs[1] & 0xFE) | 1);
      }
    }
    return chr[((bank % banks) * 0x400) + (addr & 0x3FF)];
  }

  void _clockCounter() {
    if (irqReload || irqCounter == 0) {
      irqCounter = irqLatch;
      irqReload = false;
    } else {
      irqCounter--;
    }
    if (irqCounter == 0 && irqEnabled) irqPending = true;
  }

  @override
  void cpuCycle(int cycles) {
    if (!irqCycleMode || !irqEnabled) return;
    irqPrescaler += cycles;
    while (irqPrescaler >= 4) {
      irqPrescaler -= 4;
      _clockCounter();
      if (irqPending) break;
    }
  }

  @override
  void scanline() {
    if (!irqCycleMode) _clockCounter();
  }

  @override
  void writeCpu(int addr, int value) {
    if (addr < 0xA000) {
      if ((addr & 1) == 0) {
        bankSelect = value;
      } else {
        final target = bankSelect & 0x0F;
        regs[target] = value;
      }
    } else if (addr < 0xC000) {
      if ((addr & 1) == 0) {
        mirroring = (value & 1) != 0 ? mirrorHorizontal : mirrorVertical;
      }
    } else if (addr < 0xE000) {
      if ((addr & 1) == 0) {
        irqLatch = value;
      } else {
        irqCycleMode = (value & 1) != 0;
        irqReload = true;
        irqCounter = 0;
        irqPrescaler = 0;
      }
    } else {
      if ((addr & 1) == 0) {
        irqEnabled = false;
        irqPending = false;
      } else {
        irqEnabled = true;
      }
    }
  }

  @override
  void reset() {
    regs.fillRange(0, regs.length, 0);
    bankSelect = 0;
    irqLatch = 0;
    irqCounter = 0;
    irqPrescaler = 0;
    irqEnabled = false;
    irqPending = false;
    irqReload = false;
    irqCycleMode = false;
  }
}

class Mapper65 extends Mapper {
  Mapper65({
    required super.prg,
    required super.chr,
    required super.chrRam,
    required super.fourScreen,
    required super.initialMirroring,
  });

  final List<int> chrBanks = List<int>.filled(8, 0);
  int prg0 = 0;
  int prg1 = 1;
  bool prgSwap = false;
  int irqReload = 0;
  int irqCounter = 0;
  bool irqEnabled = false;
  bool irqPending = false;

  @override
  int get number => 65;

  @override
  String get name => 'Irem H3001';

  @override
  bool get irq => irqPending;

  @override
  int readPrg(int addr) {
    final banks = prg.length ~/ 0x2000;
    final last = banks - 1;
    final secondLast = banks >= 2 ? banks - 2 : last;
    final fixed = addr & 0x1FFF;
    int bank;
    if (!prgSwap) {
      if (addr < 0xA000) {
        bank = prg0;
      } else if (addr < 0xC000) {
        bank = prg1;
      } else if (addr < 0xE000) {
        bank = secondLast;
      } else {
        bank = last;
      }
    } else {
      if (addr < 0xA000) {
        bank = secondLast;
      } else if (addr < 0xC000) {
        bank = prg1;
      } else if (addr < 0xE000) {
        bank = prg0;
      } else {
        bank = last;
      }
    }
    return prg[((bank % banks) * 0x2000) + fixed];
  }

  @override
  int readChr(int addr) {
    final banks = chr.length ~/ 0x400;
    final b = chrBanks[(addr >> 10) & 7];
    return chr[((b % banks) * 0x400) + (addr & 0x3FF)];
  }

  @override
  void cpuCycle(int cycles) {
    if (!irqEnabled || irqCounter == 0) return;
    if (cycles >= irqCounter) {
      irqCounter = 0;
      irqPending = true;
      irqEnabled = false;
    } else {
      irqCounter -= cycles;
    }
  }

  @override
  void writeCpu(int addr, int value) {
    switch (addr) {
      case 0x8000:
        prg0 = value;
        break;
      case 0xA000:
        prg1 = value;
        break;
      case 0x9000:
        prgSwap = (value & 0x80) != 0;
        break;
      case 0x9001:
        {
          final mode = (value >> 6) & 0x03;
          mirroring = mode == 0
              ? mirrorVertical
              : mode == 2
              ? mirrorHorizontal
              : mirrorSingle0;
        }
        break;
      case 0x9003:
        irqEnabled = (value & 0x80) != 0;
        irqPending = false;
        break;
      case 0x9004:
        irqCounter = irqReload;
        irqPending = false;
        break;
      case 0x9005:
        irqReload = (irqReload & 0x00FF) | (value << 8);
        break;
      case 0x9006:
        irqReload = (irqReload & 0xFF00) | value;
        break;
      default:
        if (addr >= 0xB000 && addr <= 0xB007) {
          chrBanks[addr & 7] = value;
        }
    }
  }

  @override
  void reset() {
    chrBanks.fillRange(0, chrBanks.length, 0);
    prg0 = 0;
    prg1 = 1;
    prgSwap = false;
    irqReload = 0;
    irqCounter = 0;
    irqEnabled = false;
    irqPending = false;
  }
}
