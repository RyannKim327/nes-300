const int flagC = 0x01;
const int flagZ = 0x02;
const int flagI = 0x04;
const int flagD = 0x08;
const int flagB = 0x10;
const int flagU = 0x20;
const int flagV = 0x40;
const int flagN = 0x80;

enum _Mode { imp, acc, imm, zp, zpx, zpy, abs, abx, aby, ind, izx, izy, rel }

class Cpu {
  Cpu({required this.read, required this.write});

  final int Function(int addr) read;
  final void Function(int addr, int value) write;

  int a = 0;
  int x = 0;
  int y = 0;
  int sp = 0xFD;
  int pc = 0;
  int p = flagU | flagI;
  int stallCycles = 0;

  bool nmiPending = false;
  bool irqLine = false;

  bool _pageCrossed = false;

  void reset() {
    a = 0;
    x = 0;
    y = 0;
    sp = 0xFD;
    p = flagU | flagI;
    pc = read(0xFFFC) | (read(0xFFFD) << 8);
    stallCycles = 0;
    nmiPending = false;
    irqLine = false;
  }

  void nmi() {
    nmiPending = true;
  }

  void stall(int cycles) {
    stallCycles += cycles;
  }

  bool _flag(int mask) => (p & mask) != 0;

  void _setFlag(int mask, bool value) {
    if (value) {
      p |= mask;
    } else {
      p &= ~mask;
    }
  }

  void _nz(int value) {
    _setFlag(flagZ, (value & 0xFF) == 0);
    _setFlag(flagN, (value & 0x80) != 0);
  }

  void _push(int value) {
    write(0x100 | sp, value & 0xFF);
    sp = (sp - 1) & 0xFF;
  }

  int _pull() {
    sp = (sp + 1) & 0xFF;
    return read(0x100 | sp);
  }

  int _fetch() {
    final value = read(pc);
    pc = (pc + 1) & 0xFFFF;
    return value;
  }

  int _fetch16() {
    final low = _fetch();
    final high = _fetch();
    return low | (high << 8);
  }

  int _address(_Mode mode) {
    _pageCrossed = false;
    switch (mode) {
      case _Mode.imp:
      case _Mode.acc:
        return 0;
      case _Mode.imm:
        final address = pc;
        pc = (pc + 1) & 0xFFFF;
        return address;
      case _Mode.zp:
        return _fetch();
      case _Mode.zpx:
        return (_fetch() + x) & 0xFF;
      case _Mode.zpy:
        return (_fetch() + y) & 0xFF;
      case _Mode.abs:
        return _fetch16();
      case _Mode.abx:
        final base = _fetch16();
        final address = (base + x) & 0xFFFF;
        _pageCrossed = (base & 0xFF00) != (address & 0xFF00);
        return address;
      case _Mode.aby:
        final base = _fetch16();
        final address = (base + y) & 0xFFFF;
        _pageCrossed = (base & 0xFF00) != (address & 0xFF00);
        return address;
      case _Mode.ind:
        final pointer = _fetch16();
        final low = read(pointer);
        final high = read((pointer & 0xFF00) | ((pointer + 1) & 0xFF));
        return low | (high << 8);
      case _Mode.izx:
        final pointer = (_fetch() + x) & 0xFF;
        return read(pointer) | (read((pointer + 1) & 0xFF) << 8);
      case _Mode.izy:
        final pointer = _fetch();
        final base = read(pointer) | (read((pointer + 1) & 0xFF) << 8);
        final address = (base + y) & 0xFFFF;
        _pageCrossed = (base & 0xFF00) != (address & 0xFF00);
        return address;
      case _Mode.rel:
        final offset = _fetch();
        return (pc + (offset < 0x80 ? offset : offset - 0x100)) & 0xFFFF;
    }
  }

  int _readOperand(_Mode mode) => read(_address(mode));

  void _interrupt(int vector, bool isBreak) {
    _push((pc >> 8) & 0xFF);
    _push(pc & 0xFF);
    _push((p & ~flagB) | flagU | (isBreak ? flagB : 0));
    _setFlag(flagI, true);
    final low = read(vector);
    final high = read((vector + 1) & 0xFFFF);
    pc = low | (high << 8);
  }

  int _adc(int value) {
    final carry = _flag(flagC) ? 1 : 0;
    final sum = a + value + carry;
    _setFlag(flagC, sum > 0xFF);
    _setFlag(flagV, ((a ^ sum) & (value ^ sum) & 0x80) != 0);
    a = sum & 0xFF;
    _nz(a);
    return a;
  }

  int _sbc(int value) => _adc(value ^ 0xFF);

  void _compare(int reg, int value) {
    final result = (reg - value) & 0x1FF;
    _setFlag(flagC, reg >= value);
    _setFlag(flagZ, (result & 0xFF) == 0);
    _setFlag(flagN, (result & 0x80) != 0);
  }

  int _asl(int value) {
    _setFlag(flagC, (value & 0x80) != 0);
    final result = (value << 1) & 0xFF;
    _nz(result);
    return result;
  }

  int _lsr(int value) {
    _setFlag(flagC, (value & 1) != 0);
    final result = (value >> 1) & 0xFF;
    _nz(result);
    return result;
  }

  int _rol(int value) {
    final carry = _flag(flagC) ? 1 : 0;
    _setFlag(flagC, (value & 0x80) != 0);
    final result = ((value << 1) | carry) & 0xFF;
    _nz(result);
    return result;
  }

  int _ror(int value) {
    final carry = _flag(flagC) ? 1 : 0;
    _setFlag(flagC, (value & 1) != 0);
    final result = ((value >> 1) | (carry << 7)) & 0xFF;
    _nz(result);
    return result;
  }

  int _branch(bool condition) {
    if (!condition) {
      pc = (pc + 1) & 0xFFFF;
      return 2;
    }
    final oldPc = pc;
    final target = _address(_Mode.rel);
    pc = target;
    var cycles = 3;
    if ((oldPc & 0xFF00) != (target & 0xFF00)) cycles++;
    return cycles;
  }

  int _readCycles(_Mode mode) {
    switch (mode) {
      case _Mode.imm:
        return 2;
      case _Mode.zp:
        return 3;
      case _Mode.zpx:
      case _Mode.zpy:
        return 4;
      case _Mode.abs:
        return 4;
      case _Mode.abx:
      case _Mode.aby:
        return _pageCrossed ? 5 : 4;
      case _Mode.izx:
        return 6;
      case _Mode.izy:
        return _pageCrossed ? 6 : 5;
      default:
        return 0;
    }
  }

  int _takeStall() {
    final cycles = stallCycles;
    stallCycles = 0;
    return cycles;
  }

  int _rmwOp(
    _Mode mode,
    int Function(int) operation,
    void Function(int) apply,
  ) {
    final address = _address(mode);
    final value = operation(read(address));
    write(address, value);
    apply(value);
    return switch (mode) {
      _Mode.zp => 5,
      _Mode.zpx => 6,
      _Mode.abs => 6,
      _Mode.abx => 7,
      _Mode.aby => 7,
      _Mode.izx => 8,
      _Mode.izy => 8,
      _ => 5,
    };
  }

  int step() {
    if (nmiPending) {
      nmiPending = false;
      _interrupt(0xFFFA, false);
      return 7 + _takeStall();
    }
    if (irqLine && !_flag(flagI)) {
      _interrupt(0xFFFE, false);
      return 7 + _takeStall();
    }

    final opcode = _fetch();
    final cycles = _execute(opcode);
    return cycles + _takeStall();
  }

  int _execute(int opcode) {
    switch (opcode) {
      case 0x00:
        pc = (pc + 1) & 0xFFFF;
        _interrupt(0xFFFE, true);
        return 7;
      case 0x01:
        a |= _readOperand(_Mode.izx);
        _nz(a);
        return 6;
      case 0x05:
        a |= _readOperand(_Mode.zp);
        _nz(a);
        return 3;
      case 0x06:
        {
          final address = _address(_Mode.zp);
          final value = _asl(read(address));
          write(address, value);
        }
        return 5;
      case 0x08:
        _push(p | flagB | flagU);
        return 3;
      case 0x09:
        a |= _readOperand(_Mode.imm);
        _nz(a);
        return 2;
      case 0x0A:
        a = _asl(a);
        return 2;
      case 0x0C:
        _address(_Mode.abs);
        return 4;
      case 0x0D:
        a |= _readOperand(_Mode.abs);
        _nz(a);
        return 4;
      case 0x0E:
        {
          final address = _address(_Mode.abs);
          final value = _asl(read(address));
          write(address, value);
        }
        return 6;
      case 0x10:
        return _branch(!_flag(flagN));
      case 0x11:
        {
          final value = _readOperand(_Mode.izy);
          final cycles = _readCycles(_Mode.izy);
          a |= value;
          _nz(a);
          return cycles;
        }
      case 0x14:
        _address(_Mode.zpx);
        return 4;
      case 0x15:
        a |= _readOperand(_Mode.zpx);
        _nz(a);
        return 4;
      case 0x16:
        {
          final address = _address(_Mode.zpx);
          final value = _asl(read(address));
          write(address, value);
        }
        return 6;
      case 0x18:
        _setFlag(flagC, false);
        return 2;
      case 0x19:
        {
          final value = _readOperand(_Mode.aby);
          final cycles = _readCycles(_Mode.aby);
          a |= value;
          _nz(a);
          return cycles;
        }
      case 0x1A:
      case 0x3A:
      case 0x5A:
      case 0x7A:
      case 0xDA:
      case 0xFA:
        return 2;
      case 0x1C:
      case 0x3C:
      case 0x5C:
      case 0x7C:
      case 0xDC:
      case 0xFC:
        _address(_Mode.abx);
        return 4;
      case 0x1D:
        {
          final value = _readOperand(_Mode.abx);
          final cycles = _readCycles(_Mode.abx);
          a |= value;
          _nz(a);
          return cycles;
        }
      case 0x1E:
        {
          final address = _address(_Mode.abx);
          final value = _asl(read(address));
          write(address, value);
        }
        return 7;
      case 0x20:
        {
          final target = _fetch16();
          final returnAddress = (pc - 1) & 0xFFFF;
          _push((returnAddress >> 8) & 0xFF);
          _push(returnAddress & 0xFF);
          pc = target;
        }
        return 6;
      case 0x21:
        a &= _readOperand(_Mode.izx);
        _nz(a);
        return 6;
      case 0x24:
        {
          final value = _readOperand(_Mode.zp);
          _setFlag(flagZ, (a & value) == 0);
          _setFlag(flagN, (value & 0x80) != 0);
          _setFlag(flagV, (value & 0x40) != 0);
        }
        return 3;
      case 0x25:
        a &= _readOperand(_Mode.zp);
        _nz(a);
        return 3;
      case 0x26:
        {
          final address = _address(_Mode.zp);
          final value = _rol(read(address));
          write(address, value);
        }
        return 5;
      case 0x28:
        p = (_pull() & ~flagB) | flagU;
        return 4;
      case 0x29:
        a &= _readOperand(_Mode.imm);
        _nz(a);
        return 2;
      case 0x2A:
        a = _rol(a);
        return 2;
      case 0x2C:
        {
          final value = _readOperand(_Mode.abs);
          _setFlag(flagZ, (a & value) == 0);
          _setFlag(flagN, (value & 0x80) != 0);
          _setFlag(flagV, (value & 0x40) != 0);
        }
        return 4;
      case 0x2D:
        a &= _readOperand(_Mode.abs);
        _nz(a);
        return 4;
      case 0x2E:
        {
          final address = _address(_Mode.abs);
          final value = _rol(read(address));
          write(address, value);
        }
        return 6;
      case 0x30:
        return _branch(_flag(flagN));
      case 0x31:
        {
          final value = _readOperand(_Mode.izy);
          final cycles = _readCycles(_Mode.izy);
          a &= value;
          _nz(a);
          return cycles;
        }
      case 0x34:
        _address(_Mode.zpx);
        return 4;
      case 0x35:
        a &= _readOperand(_Mode.zpx);
        _nz(a);
        return 4;
      case 0x36:
        {
          final address = _address(_Mode.zpx);
          final value = _rol(read(address));
          write(address, value);
        }
        return 6;
      case 0x38:
        _setFlag(flagC, true);
        return 2;
      case 0x39:
        {
          final value = _readOperand(_Mode.aby);
          final cycles = _readCycles(_Mode.aby);
          a &= value;
          _nz(a);
          return cycles;
        }
      case 0x3D:
        {
          final value = _readOperand(_Mode.abx);
          final cycles = _readCycles(_Mode.abx);
          a &= value;
          _nz(a);
          return cycles;
        }
      case 0x3E:
        {
          final address = _address(_Mode.abx);
          final value = _rol(read(address));
          write(address, value);
        }
        return 7;
      case 0x40:
        p = (_pull() & ~flagB) | flagU;
        final low = _pull();
        final high = _pull();
        pc = low | (high << 8);
        return 6;
      case 0x41:
        a ^= _readOperand(_Mode.izx);
        _nz(a);
        return 6;
      case 0x04:
      case 0x44:
        _address(_Mode.zp);
        return 3;
      case 0x45:
        a ^= _readOperand(_Mode.zp);
        _nz(a);
        return 3;
      case 0x46:
        {
          final address = _address(_Mode.zp);
          final value = _lsr(read(address));
          write(address, value);
        }
        return 5;
      case 0x48:
        _push(a);
        return 3;
      case 0x49:
        a ^= _readOperand(_Mode.imm);
        _nz(a);
        return 2;
      case 0x4A:
        a = _lsr(a);
        return 2;
      case 0x4C:
        pc = _fetch16();
        return 3;
      case 0x4D:
        a ^= _readOperand(_Mode.abs);
        _nz(a);
        return 4;
      case 0x4E:
        {
          final address = _address(_Mode.abs);
          final value = _lsr(read(address));
          write(address, value);
        }
        return 6;
      case 0x50:
        return _branch(!_flag(flagV));
      case 0x51:
        {
          final value = _readOperand(_Mode.izy);
          final cycles = _readCycles(_Mode.izy);
          a ^= value;
          _nz(a);
          return cycles;
        }
      case 0x54:
        _address(_Mode.zpx);
        return 4;
      case 0x55:
        a ^= _readOperand(_Mode.zpx);
        _nz(a);
        return 4;
      case 0x56:
        {
          final address = _address(_Mode.zpx);
          final value = _lsr(read(address));
          write(address, value);
        }
        return 6;
      case 0x58:
        _setFlag(flagI, false);
        return 2;
      case 0x59:
        {
          final value = _readOperand(_Mode.aby);
          final cycles = _readCycles(_Mode.aby);
          a ^= value;
          _nz(a);
          return cycles;
        }
      case 0x5D:
        {
          final value = _readOperand(_Mode.abx);
          final cycles = _readCycles(_Mode.abx);
          a ^= value;
          _nz(a);
          return cycles;
        }
      case 0x5E:
        {
          final address = _address(_Mode.abx);
          final value = _lsr(read(address));
          write(address, value);
        }
        return 7;
      case 0x60:
        {
          final low = _pull();
          final high = _pull();
          pc = ((low | (high << 8)) + 1) & 0xFFFF;
        }
        return 6;
      case 0x61:
        _adc(_readOperand(_Mode.izx));
        return 6;
      case 0x64:
        _address(_Mode.zp);
        return 3;
      case 0x65:
        _adc(_readOperand(_Mode.zp));
        return 3;
      case 0x66:
        {
          final address = _address(_Mode.zp);
          final value = _ror(read(address));
          write(address, value);
        }
        return 5;
      case 0x68:
        a = _pull();
        _nz(a);
        return 4;
      case 0x69:
        _adc(_readOperand(_Mode.imm));
        return 2;
      case 0x6A:
        a = _ror(a);
        return 2;
      case 0x6C:
        {
          final pointer = _fetch16();
          final low = read(pointer);
          final high = read((pointer & 0xFF00) | ((pointer + 1) & 0xFF));
          pc = low | (high << 8);
        }
        return 5;
      case 0x6D:
        _adc(_readOperand(_Mode.abs));
        return 4;
      case 0x6E:
        {
          final address = _address(_Mode.abs);
          final value = _ror(read(address));
          write(address, value);
        }
        return 6;
      case 0x70:
        return _branch(_flag(flagV));
      case 0x71:
        {
          final value = _readOperand(_Mode.izy);
          final cycles = _readCycles(_Mode.izy);
          _adc(value);
          return cycles;
        }
      case 0x74:
        _address(_Mode.zpx);
        return 4;
      case 0x75:
        _adc(_readOperand(_Mode.zpx));
        return 4;
      case 0x76:
        {
          final address = _address(_Mode.zpx);
          final value = _ror(read(address));
          write(address, value);
        }
        return 6;
      case 0x78:
        _setFlag(flagI, true);
        return 2;
      case 0x79:
        {
          final value = _readOperand(_Mode.aby);
          final cycles = _readCycles(_Mode.aby);
          _adc(value);
          return cycles;
        }
      case 0x7D:
        {
          final value = _readOperand(_Mode.abx);
          final cycles = _readCycles(_Mode.abx);
          _adc(value);
          return cycles;
        }
      case 0x7E:
        {
          final address = _address(_Mode.abx);
          final value = _ror(read(address));
          write(address, value);
        }
        return 7;
      case 0x80:
      case 0x82:
      case 0x89:
      case 0xC2:
      case 0xE2:
        _address(_Mode.imm);
        return 2;
      case 0x81:
        write(_address(_Mode.izx), a);
        return 6;
      case 0x84:
        write(_address(_Mode.zp), y);
        return 3;
      case 0x85:
        write(_address(_Mode.zp), a);
        return 3;
      case 0x86:
        write(_address(_Mode.zp), x);
        return 3;
      case 0x88:
        y = (y - 1) & 0xFF;
        _nz(y);
        return 2;
      case 0x8A:
        a = x;
        _nz(a);
        return 2;
      case 0x8C:
        write(_address(_Mode.abs), y);
        return 4;
      case 0x8D:
        write(_address(_Mode.abs), a);
        return 4;
      case 0x8E:
        write(_address(_Mode.abs), x);
        return 4;
      case 0x90:
        return _branch(!_flag(flagC));
      case 0x91:
        write(_address(_Mode.izy), a);
        return 6;
      case 0x94:
        write(_address(_Mode.zpx), y);
        return 4;
      case 0x95:
        write(_address(_Mode.zpx), a);
        return 4;
      case 0x96:
        write(_address(_Mode.zpy), x);
        return 4;
      case 0x98:
        a = y;
        _nz(a);
        return 2;
      case 0x99:
        write(_address(_Mode.aby), a);
        return 5;
      case 0x9A:
        sp = x;
        return 2;
      case 0x9D:
        write(_address(_Mode.abx), a);
        return 5;
      case 0xA0:
        y = _readOperand(_Mode.imm);
        _nz(y);
        return 2;
      case 0xA1:
        a = _readOperand(_Mode.izx);
        _nz(a);
        return 6;
      case 0xA2:
        x = _readOperand(_Mode.imm);
        _nz(x);
        return 2;
      case 0xA4:
        y = _readOperand(_Mode.zp);
        _nz(y);
        return 3;
      case 0xA5:
        a = _readOperand(_Mode.zp);
        _nz(a);
        return 3;
      case 0xA6:
        x = _readOperand(_Mode.zp);
        _nz(x);
        return 3;
      case 0xA7:
        x = _readOperand(_Mode.zp);
        a = x;
        _nz(a);
        return 3;
      case 0xA8:
        y = a;
        _nz(y);
        return 2;
      case 0xA9:
        a = _readOperand(_Mode.imm);
        _nz(a);
        return 2;
      case 0xAA:
        x = a;
        _nz(x);
        return 2;
      case 0xAC:
        y = _readOperand(_Mode.abs);
        _nz(y);
        return 4;
      case 0xAD:
        a = _readOperand(_Mode.abs);
        _nz(a);
        return 4;
      case 0xAE:
        x = _readOperand(_Mode.abs);
        _nz(x);
        return 4;
      case 0xAF:
        x = _readOperand(_Mode.abs);
        a = x;
        _nz(a);
        return 4;
      case 0xB0:
        return _branch(_flag(flagC));
      case 0xB1:
        {
          final value = _readOperand(_Mode.izy);
          final cycles = _readCycles(_Mode.izy);
          a = value;
          _nz(a);
          return cycles;
        }
      case 0xB3:
        {
          final value = _readOperand(_Mode.izy);
          final cycles = _readCycles(_Mode.izy);
          a = value;
          x = value;
          _nz(a);
          return cycles;
        }
      case 0xB4:
        y = _readOperand(_Mode.zpx);
        _nz(y);
        return 4;
      case 0xB5:
        a = _readOperand(_Mode.zpx);
        _nz(a);
        return 4;
      case 0xB6:
        x = _readOperand(_Mode.zpy);
        _nz(x);
        return 4;
      case 0xB7:
        x = _readOperand(_Mode.zpy);
        a = x;
        _nz(a);
        return 4;
      case 0xB8:
        _setFlag(flagV, false);
        return 2;
      case 0xB9:
        {
          final value = _readOperand(_Mode.aby);
          final cycles = _readCycles(_Mode.aby);
          a = value;
          _nz(a);
          return cycles;
        }
      case 0xBA:
        x = sp;
        _nz(x);
        return 2;
      case 0xBB:
        {
          final value = _readOperand(_Mode.aby);
          final cycles = _readCycles(_Mode.aby);
          sp = x = value;
          _nz(x);
          return cycles;
        }
      case 0xBC:
        y = _readOperand(_Mode.abx);
        _nz(y);
        return _readCycles(_Mode.abx);
      case 0xBD:
        {
          final value = _readOperand(_Mode.abx);
          final cycles = _readCycles(_Mode.abx);
          a = value;
          _nz(a);
          return cycles;
        }
      case 0xBE:
        x = _readOperand(_Mode.aby);
        _nz(x);
        return _readCycles(_Mode.aby);
      case 0xBF:
        {
          final value = _readOperand(_Mode.aby);
          final cycles = _readCycles(_Mode.aby);
          a = x = value;
          _nz(a);
          return cycles;
        }
      case 0xC0:
        _compare(y, _readOperand(_Mode.imm));
        return 2;
      case 0xC1:
        _compare(a, _readOperand(_Mode.izx));
        return 6;
      case 0xC3:
        {
          final address = _address(_Mode.izx);
          final value = (read(address) - 1) & 0xFF;
          write(address, value);
          _compare(a, value);
        }
        return 8;
      case 0xC4:
        _compare(y, _readOperand(_Mode.zp));
        return 3;
      case 0xC5:
        _compare(a, _readOperand(_Mode.zp));
        return 3;
      case 0xC6:
        {
          final address = _address(_Mode.zp);
          final value = (read(address) - 1) & 0xFF;
          write(address, value);
          _nz(value);
        }
        return 5;
      case 0xC7:
        {
          final address = _address(_Mode.zp);
          final value = (read(address) - 1) & 0xFF;
          write(address, value);
          _compare(a, value);
        }
        return 5;
      case 0xC8:
        y = (y + 1) & 0xFF;
        _nz(y);
        return 2;
      case 0xC9:
        _compare(a, _readOperand(_Mode.imm));
        return 2;
      case 0xCA:
        x = (x - 1) & 0xFF;
        _nz(x);
        return 2;
      case 0xCB:
        {
          final value = _readOperand(_Mode.imm);
          final base = a & x;
          _setFlag(flagC, base >= value);
          x = (base - value) & 0xFF;
          _nz(x);
        }
        return 2;
      case 0xCC:
        _compare(y, _readOperand(_Mode.abs));
        return 4;
      case 0xCD:
        _compare(a, _readOperand(_Mode.abs));
        return 4;
      case 0xCE:
        {
          final address = _address(_Mode.abs);
          final value = (read(address) - 1) & 0xFF;
          write(address, value);
          _nz(value);
        }
        return 6;
      case 0xCF:
        {
          final address = _address(_Mode.abs);
          final value = (read(address) - 1) & 0xFF;
          write(address, value);
          _compare(a, value);
        }
        return 6;
      case 0xD0:
        return _branch(!_flag(flagZ));
      case 0xD1:
        {
          final value = _readOperand(_Mode.izy);
          final cycles = _readCycles(_Mode.izy);
          _compare(a, value);
          return cycles;
        }
      case 0xD3:
        {
          final address = _address(_Mode.izy);
          final value = (read(address) - 1) & 0xFF;
          write(address, value);
          _compare(a, value);
        }
        return 8;
      case 0xD4:
        _address(_Mode.zpx);
        return 4;
      case 0xD5:
        _compare(a, _readOperand(_Mode.zpx));
        return 4;
      case 0xD6:
        {
          final address = _address(_Mode.zpx);
          final value = (read(address) - 1) & 0xFF;
          write(address, value);
          _nz(value);
        }
        return 6;
      case 0xD7:
        {
          final address = _address(_Mode.zpx);
          final value = (read(address) - 1) & 0xFF;
          write(address, value);
          _compare(a, value);
        }
        return 6;
      case 0xD8:
        _setFlag(flagD, false);
        return 2;
      case 0xD9:
        {
          final value = _readOperand(_Mode.aby);
          final cycles = _readCycles(_Mode.aby);
          _compare(a, value);
          return cycles;
        }
      case 0xDB:
        {
          final address = _address(_Mode.aby);
          final value = (read(address) - 1) & 0xFF;
          write(address, value);
          _compare(a, value);
        }
        return 7;
      case 0xDD:
        {
          final value = _readOperand(_Mode.abx);
          final cycles = _readCycles(_Mode.abx);
          _compare(a, value);
          return cycles;
        }
      case 0xDE:
        {
          final address = _address(_Mode.abx);
          final value = (read(address) - 1) & 0xFF;
          write(address, value);
          _nz(value);
        }
        return 7;
      case 0xDF:
        {
          final address = _address(_Mode.abx);
          final value = (read(address) - 1) & 0xFF;
          write(address, value);
          _compare(a, value);
        }
        return 7;
      case 0xE0:
        _compare(x, _readOperand(_Mode.imm));
        return 2;
      case 0xE1:
        _sbc(_readOperand(_Mode.izx));
        return 6;
      case 0xE3:
        {
          final address = _address(_Mode.izx);
          final value = (read(address) + 1) & 0xFF;
          write(address, value);
          _sbc(value);
        }
        return 8;
      case 0xE4:
        _compare(x, _readOperand(_Mode.zp));
        return 3;
      case 0xE5:
        _sbc(_readOperand(_Mode.zp));
        return 3;
      case 0xE6:
        {
          final address = _address(_Mode.zp);
          final value = (read(address) + 1) & 0xFF;
          write(address, value);
          _nz(value);
        }
        return 5;
      case 0xE7:
        {
          final address = _address(_Mode.zp);
          final value = (read(address) + 1) & 0xFF;
          write(address, value);
          _sbc(value);
        }
        return 5;
      case 0xE8:
        x = (x + 1) & 0xFF;
        _nz(x);
        return 2;
      case 0xE9:
      case 0xEB:
        _sbc(_readOperand(_Mode.imm));
        return 2;
      case 0xEA:
        return 2;
      case 0xEC:
        _compare(x, _readOperand(_Mode.abs));
        return 4;
      case 0xED:
        _sbc(_readOperand(_Mode.abs));
        return 4;
      case 0xEE:
        {
          final address = _address(_Mode.abs);
          final value = (read(address) + 1) & 0xFF;
          write(address, value);
          _nz(value);
        }
        return 6;
      case 0xEF:
        {
          final address = _address(_Mode.abs);
          final value = (read(address) + 1) & 0xFF;
          write(address, value);
          _sbc(value);
        }
        return 6;
      case 0xF0:
        return _branch(_flag(flagZ));
      case 0xF1:
        {
          final value = _readOperand(_Mode.izy);
          final cycles = _readCycles(_Mode.izy);
          _sbc(value);
          return cycles;
        }
      case 0xF3:
        {
          final address = _address(_Mode.izy);
          final value = (read(address) + 1) & 0xFF;
          write(address, value);
          _sbc(value);
        }
        return 8;
      case 0xF4:
        _address(_Mode.zpx);
        return 4;
      case 0xF5:
        _sbc(_readOperand(_Mode.zpx));
        return 4;
      case 0xF6:
        {
          final address = _address(_Mode.zpx);
          final value = (read(address) + 1) & 0xFF;
          write(address, value);
          _nz(value);
        }
        return 6;
      case 0xF7:
        {
          final address = _address(_Mode.zpx);
          final value = (read(address) + 1) & 0xFF;
          write(address, value);
          _sbc(value);
        }
        return 6;
      case 0xF8:
        _setFlag(flagD, true);
        return 2;
      case 0xF9:
        {
          final value = _readOperand(_Mode.aby);
          final cycles = _readCycles(_Mode.aby);
          _sbc(value);
          return cycles;
        }
      case 0xFB:
        {
          final address = _address(_Mode.aby);
          final value = (read(address) + 1) & 0xFF;
          write(address, value);
          _sbc(value);
        }
        return 7;
      case 0xFD:
        {
          final value = _readOperand(_Mode.abx);
          final cycles = _readCycles(_Mode.abx);
          _sbc(value);
          return cycles;
        }
      case 0xFE:
        {
          final address = _address(_Mode.abx);
          final value = (read(address) + 1) & 0xFF;
          write(address, value);
          _nz(value);
        }
        return 7;
      case 0xFF:
        {
          final address = _address(_Mode.abx);
          final value = (read(address) + 1) & 0xFF;
          write(address, value);
          _sbc(value);
        }
        return 7;
      case 0x87:
        write(_address(_Mode.zp), a & x);
        return 3;
      case 0x8F:
        write(_address(_Mode.abs), a & x);
        return 4;
      case 0x97:
        write(_address(_Mode.zpy), a & x);
        return 4;
      case 0x9F:
        write(_address(_Mode.aby), a & x);
        return 5;
      case 0xA3:
        {
          final value = _readOperand(_Mode.izx);
          a = value;
          x = value;
          _nz(a);
        }
        return 6;
      case 0xAB:
        a = x = _readOperand(_Mode.imm);
        _nz(a);
        return 2;
      case 0x0B:
      case 0x2B:
        {
          final value = _readOperand(_Mode.imm);
          a &= value;
          _nz(a);
          _setFlag(flagC, _flag(flagN));
        }
        return 2;
      case 0x4B:
        {
          final value = _readOperand(_Mode.imm);
          a &= value;
          a = _lsr(a);
        }
        return 2;
      case 0x6B:
        {
          final value = _readOperand(_Mode.imm);
          a &= value;
          a = _ror(a);
          _setFlag(flagC, (a & 0x40) != 0);
          _setFlag(flagV, ((a & 0x40) ^ ((a & 0x20) << 1)) != 0);
        }
        return 2;
      case 0x83:
        write(_address(_Mode.izx), a & x);
        return 6;
      case 0x93:
        write(_address(_Mode.izy), a & x);
        return 6;
      case 0x9C:
        {
          final base = _fetch16();
          final address = (base + x) & 0xFFFF;
          write(address, y);
        }
        return 5;
      case 0x03:
        return _rmwOp(_Mode.izx, _asl, (value) {
          a |= value;
          _nz(a);
        });
      case 0x07:
        return _rmwOp(_Mode.zp, _asl, (value) {
          a |= value;
          _nz(a);
        });
      case 0x0F:
        return _rmwOp(_Mode.abs, _asl, (value) {
          a |= value;
          _nz(a);
        });
      case 0x13:
        return _rmwOp(_Mode.izy, _asl, (value) {
          a |= value;
          _nz(a);
        });
      case 0x17:
        return _rmwOp(_Mode.zpx, _asl, (value) {
          a |= value;
          _nz(a);
        });
      case 0x1B:
        return _rmwOp(_Mode.aby, _asl, (value) {
          a |= value;
          _nz(a);
        });
      case 0x1F:
        return _rmwOp(_Mode.abx, _asl, (value) {
          a |= value;
          _nz(a);
        });
      case 0x23:
        return _rmwOp(_Mode.izx, _rol, (value) {
          a &= value;
          _nz(a);
        });
      case 0x27:
        return _rmwOp(_Mode.zp, _rol, (value) {
          a &= value;
          _nz(a);
        });
      case 0x2F:
        return _rmwOp(_Mode.abs, _rol, (value) {
          a &= value;
          _nz(a);
        });
      case 0x33:
        return _rmwOp(_Mode.izy, _rol, (value) {
          a &= value;
          _nz(a);
        });
      case 0x37:
        return _rmwOp(_Mode.zpx, _rol, (value) {
          a &= value;
          _nz(a);
        });
      case 0x3B:
        return _rmwOp(_Mode.aby, _rol, (value) {
          a &= value;
          _nz(a);
        });
      case 0x3F:
        return _rmwOp(_Mode.abx, _rol, (value) {
          a &= value;
          _nz(a);
        });
      case 0x43:
        return _rmwOp(_Mode.izx, _lsr, (value) {
          a ^= value;
          _nz(a);
        });
      case 0x47:
        return _rmwOp(_Mode.zp, _lsr, (value) {
          a ^= value;
          _nz(a);
        });
      case 0x4F:
        return _rmwOp(_Mode.abs, _lsr, (value) {
          a ^= value;
          _nz(a);
        });
      case 0x53:
        return _rmwOp(_Mode.izy, _lsr, (value) {
          a ^= value;
          _nz(a);
        });
      case 0x57:
        return _rmwOp(_Mode.zpx, _lsr, (value) {
          a ^= value;
          _nz(a);
        });
      case 0x5B:
        return _rmwOp(_Mode.aby, _lsr, (value) {
          a ^= value;
          _nz(a);
        });
      case 0x5F:
        return _rmwOp(_Mode.abx, _lsr, (value) {
          a ^= value;
          _nz(a);
        });
      case 0x63:
        return _rmwOp(_Mode.izx, _ror, _adc);
      case 0x67:
        return _rmwOp(_Mode.zp, _ror, _adc);
      case 0x6F:
        return _rmwOp(_Mode.abs, _ror, _adc);
      case 0x73:
        return _rmwOp(_Mode.izy, _ror, _adc);
      case 0x77:
        return _rmwOp(_Mode.zpx, _ror, _adc);
      case 0x7B:
        return _rmwOp(_Mode.aby, _ror, _adc);
      case 0x7F:
        return _rmwOp(_Mode.abx, _ror, _adc);
      case 0x8B:
        a = (a | 0xEE) & x & _readOperand(_Mode.imm);
        _nz(a);
        return 2;
      case 0x9B:
        {
          final base = _fetch16();
          final address = (base + y) & 0xFFFF;
          sp = a & x;
          write(address, sp & (((base >> 8) + 1) & 0xFF));
        }
        return 5;
      case 0x9E:
        {
          final base = _fetch16();
          final address = (base + y) & 0xFFFF;
          write(address, x & (((base >> 8) + 1) & 0xFF));
        }
        return 5;
      default:
        return 2;
    }
  }
}
