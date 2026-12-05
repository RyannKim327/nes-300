import 'dart:typed_data';

const List<int> _lengthTable = [
  10,
  254,
  20,
  2,
  40,
  4,
  80,
  6,
  160,
  8,
  60,
  10,
  14,
  12,
  26,
  14,
  12,
  16,
  24,
  18,
  48,
  20,
  96,
  22,
  192,
  24,
  72,
  26,
  16,
  28,
  32,
  30,
];

const List<List<int>> _dutyTable = [
  [0, 1, 0, 0, 0, 0, 0, 0],
  [0, 1, 1, 0, 0, 0, 0, 0],
  [0, 1, 1, 1, 1, 0, 0, 0],
  [1, 0, 0, 1, 1, 1, 1, 1],
];

const List<int> _triangleTable = [
  15,
  14,
  13,
  12,
  11,
  10,
  9,
  8,
  7,
  6,
  5,
  4,
  3,
  2,
  1,
  0,
  0,
  1,
  2,
  3,
  4,
  5,
  6,
  7,
  8,
  9,
  10,
  11,
  12,
  13,
  14,
  15,
];

const List<int> _noisePeriodTable = [
  4,
  8,
  16,
  32,
  64,
  96,
  128,
  160,
  202,
  254,
  380,
  508,
  762,
  1016,
  2034,
  4068,
];

const List<int> _dmcPeriodTable = [
  428,
  380,
  340,
  320,
  286,
  254,
  226,
  214,
  190,
  160,
  142,
  128,
  106,
  84,
  72,
  54,
];

class Apu {
  Apu({required this.readMemory}) {
    _pulse1 = _Pulse(1);
    _pulse2 = _Pulse(2);
    _triangle = _Triangle();
    _noise = _Noise();
    _dmc = _Dmc(this);
  }

  final int Function(int address) readMemory;

  static const int _cpuClock = 1789773;
  static const int _sampleRate = 44100;

  late final _Pulse _pulse1;
  late final _Pulse _pulse2;
  late final _Triangle _triangle;
  late final _Noise _noise;
  late final _Dmc _dmc;

  final List<int> _samples = [];
  int _samplePhase = 0;
  int _frameCycles = 0;
  bool _fiveStep = false;
  bool _irqInhibit = false;
  bool _frameIrq = false;

  List<int> takeSamples() {
    if (_samples.isEmpty) return const [];
    final result = Int16List.fromList(_samples);
    _samples.clear();
    return result;
  }

  void reset() {
    _samples.clear();
    _samplePhase = 0;
    _frameCycles = 0;
    _fiveStep = false;
    _irqInhibit = false;
    _frameIrq = false;
  }

  int readStatus() {
    var value = 0;
    if (_pulse1.length > 0) value |= 0x01;
    if (_pulse2.length > 0) value |= 0x02;
    if (_triangle.length > 0) value |= 0x04;
    if (_noise.length > 0) value |= 0x08;
    if (_dmc.bytesRemaining > 0) value |= 0x10;
    if (_frameIrq) value |= 0x40;
    if (_dmc.irqFlag) value |= 0x80;
    _frameIrq = false;
    _dmc.irqFlag = false;
    return value;
  }

  void write(int address, int value) {
    final data = value & 0xFF;
    switch (address) {
      case 0x4000:
        _pulse1.writeControl(data);
      case 0x4001:
        _pulse1.writeSweep(data);
      case 0x4002:
        _pulse1.writeTimerLow(data);
      case 0x4003:
        _pulse1.writeTimerHigh(data);
      case 0x4004:
        _pulse2.writeControl(data);
      case 0x4005:
        _pulse2.writeSweep(data);
      case 0x4006:
        _pulse2.writeTimerLow(data);
      case 0x4007:
        _pulse2.writeTimerHigh(data);
      case 0x4008:
        _triangle.writeControl(data);
      case 0x400A:
        _triangle.writeTimerLow(data);
      case 0x400B:
        _triangle.writeTimerHigh(data);
      case 0x400C:
        _noise.writeControl(data);
      case 0x400E:
        _noise.writePeriod(data);
      case 0x400F:
        _noise.writeLength(data);
      case 0x4010:
        _dmc.writeControl(data);
      case 0x4011:
        _dmc.writeLevel(data);
      case 0x4012:
        _dmc.writeSampleAddress(data);
      case 0x4013:
        _dmc.writeSampleLength(data);
      case 0x4015:
        writeStatus(data);
      case 0x4017:
        writeFrameCounter(data);
    }
  }

  void writeStatus(int value) {
    final data = value & 0xFF;
    _pulse1.enabled = (data & 0x01) != 0;
    _pulse2.enabled = (data & 0x02) != 0;
    _triangle.enabled = (data & 0x04) != 0;
    _noise.enabled = (data & 0x08) != 0;
    if (!_pulse1.enabled) _pulse1.length = 0;
    if (!_pulse2.enabled) _pulse2.length = 0;
    if (!_triangle.enabled) _triangle.length = 0;
    if (!_noise.enabled) _noise.length = 0;
    if ((data & 0x10) != 0) {
      if (_dmc.bytesRemaining == 0) _dmc.restart();
    } else {
      _dmc.bytesRemaining = 0;
      _dmc.irqFlag = false;
    }
    _dmc.enabled = (data & 0x10) != 0;
  }

  void writeFrameCounter(int value) {
    final data = value & 0xFF;
    _fiveStep = (data & 0x80) != 0;
    _irqInhibit = (data & 0x40) != 0;
    if (_irqInhibit) _frameIrq = false;
    _frameCycles = 0;
    if (_fiveStep) {
      _quarterFrame();
      _halfFrame();
    }
  }

  bool get irq => _frameIrq || _dmc.irqFlag;

  void step(int cycles) {
    for (var i = 0; i < cycles; i++) {
      _stepCycle();
      _samplePhase += _sampleRate;
      if (_samplePhase >= _cpuClock) {
        _samplePhase -= _cpuClock;
        _samples.add(_mix());
      }
    }
  }

  void _stepCycle() {
    _clockFrameCounter();
    _pulse1.clockTimer();
    _pulse2.clockTimer();
    _triangle.clockTimer();
    _noise.clockTimer();
    _dmc.clockTimer();
  }

  void _clockFrameCounter() {
    if (_fiveStep) {
      if (_frameCycles == 7457 ||
          _frameCycles == 14913 ||
          _frameCycles == 22371) {
        _quarterFrame();
      }
      if (_frameCycles == 14913 || _frameCycles == 37281) {
        _halfFrame();
      }
      if (_frameCycles >= 37282) {
        _frameCycles = 0;
      }
    } else {
      if (_frameCycles == 7457 ||
          _frameCycles == 14913 ||
          _frameCycles == 22371) {
        _quarterFrame();
      }
      if (_frameCycles == 14913 || _frameCycles == 29828) {
        _halfFrame();
      }
      if (_frameCycles == 29828 && !_irqInhibit) {
        _frameIrq = true;
      }
      if (_frameCycles >= 29830) {
        _frameCycles = 0;
      }
    }
    _frameCycles++;
  }

  void _quarterFrame() {
    _pulse1.clockEnvelope();
    _pulse2.clockEnvelope();
    _noise.clockEnvelope();
    _triangle.clockLinear();
  }

  void _halfFrame() {
    _pulse1.clockLength();
    _pulse2.clockLength();
    _triangle.clockLength();
    _noise.clockLength();
  }

  int _mix() {
    final pulse = _pulse1.output + _pulse2.output;
    final triangle = _triangle.output;
    final noise = _noise.output;
    final dmc = _dmc.output;
    final value =
        pulse * 0.00752 + triangle * 0.00851 + noise * 0.00494 + dmc * 0.00335;
    final scaled = (value * 32767).round();
    if (scaled > 32767) return 32767;
    if (scaled < -32768) return -32768;
    return scaled;
  }
}

class _Envelope {
  bool start = false;
  bool constant = false;
  bool loop = false;
  int volume = 0;
  int divider = 0;
  int decay = 0;

  void writeControl(int value) {
    loop = (value & 0x20) != 0;
    constant = (value & 0x10) != 0;
    volume = value & 0x0F;
  }

  void clock() {
    if (start) {
      start = false;
      decay = 15;
      divider = volume;
    } else if (divider > 0) {
      divider--;
    } else {
      divider = volume;
      if (decay > 0) {
        decay--;
      } else if (loop) {
        decay = 15;
      }
    }
  }

  int get output => constant ? volume : decay;
}

class _Pulse {
  _Pulse(this.channel);

  final int channel;
  final _Envelope envelope = _Envelope();

  bool enabled = false;
  bool lengthHalt = false;
  int duty = 0;
  int dutyPos = 0;
  int timerPeriod = 0;
  int timer = 0;
  int length = 0;
  bool sweepEnabled = false;
  bool sweepNegate = false;
  bool sweepReload = false;
  int sweepPeriod = 0;
  int sweepShift = 0;
  int sweepDivider = 0;
  int sweepTarget = 0;
  bool sweepMuted = false;

  int get output {
    if (!enabled ||
        length == 0 ||
        timerPeriod < 8 ||
        sweepTarget > 0x7FF ||
        sweepMuted) {
      return 0;
    }
    return _dutyTable[duty][dutyPos] != 0 ? envelope.output : 0;
  }

  void writeControl(int value) {
    duty = (value >> 6) & 0x03;
    lengthHalt = (value & 0x20) != 0;
    envelope.writeControl(value);
    envelope.loop = lengthHalt;
  }

  void writeSweep(int value) {
    sweepEnabled = (value & 0x80) != 0;
    sweepPeriod = (value >> 4) & 0x07;
    sweepNegate = (value & 0x08) != 0;
    sweepShift = value & 0x07;
    sweepReload = true;
    _updateSweepTarget();
  }

  void writeTimerLow(int value) {
    timerPeriod = (timerPeriod & 0x0700) | (value & 0xFF);
    _updateSweepTarget();
  }

  void writeTimerHigh(int value) {
    timerPeriod = (timerPeriod & 0x00FF) | ((value & 0x07) << 8);
    length = _lengthTable[(value >> 3) & 0x1F];
    dutyPos = 0;
    envelope.start = true;
    _updateSweepTarget();
  }

  void clockTimer() {
    if (timer > 0) {
      timer--;
    } else {
      timer = timerPeriod;
      dutyPos = (dutyPos + 1) & 0x07;
    }
  }

  void clockEnvelope() {
    envelope.clock();
  }

  void clockLength() {
    if (length > 0 && !lengthHalt) length--;
    if (sweepDivider == 0) {
      if (sweepEnabled && sweepShift > 0 && !sweepMuted && timerPeriod >= 8) {
        timerPeriod = sweepTarget;
        _updateSweepTarget();
      }
      sweepDivider = sweepPeriod;
    } else {
      sweepDivider--;
    }
    if (sweepReload) {
      sweepDivider = sweepPeriod;
      sweepReload = false;
    }
  }

  void _updateSweepTarget() {
    final change = timerPeriod >> sweepShift;
    if (sweepNegate) {
      final target = channel == 1
          ? timerPeriod - change - 1
          : timerPeriod - change;
      sweepTarget = target < 0 ? 0 : target;
      sweepMuted = target < 0;
    } else {
      sweepTarget = timerPeriod + change;
      sweepMuted = sweepTarget > 0x7FF;
    }
  }
}

class _Triangle {
  _Triangle();

  bool enabled = false;
  bool control = false;
  bool linearReload = false;
  int reloadValue = 0;
  int linear = 0;
  int timerPeriod = 0;
  int timer = 0;
  int length = 0;
  int position = 0;

  int get output {
    if (!enabled || length == 0 || linear == 0 || timerPeriod < 2) return 0;
    return _triangleTable[position];
  }

  void writeControl(int value) {
    control = (value & 0x80) != 0;
    reloadValue = value & 0x7F;
    if (reloadValue == 0) linear = 0;
  }

  void writeTimerLow(int value) {
    timerPeriod = (timerPeriod & 0x0700) | (value & 0xFF);
  }

  void writeTimerHigh(int value) {
    timerPeriod = (timerPeriod & 0x00FF) | ((value & 0x07) << 8);
    length = _lengthTable[(value >> 3) & 0x1F];
    linearReload = true;
  }

  void clockTimer() {
    if (timer > 0) {
      timer--;
    } else {
      timer = timerPeriod;
      position = (position + 1) & 0x1F;
    }
  }

  void clockLinear() {
    if (linearReload) {
      linear = reloadValue;
      linearReload = false;
    } else if (linear > 0) {
      linear--;
    }
  }

  void clockLength() {
    if (length > 0 && !control) length--;
  }
}

class _Noise {
  _Noise();

  final _Envelope envelope = _Envelope();

  bool enabled = false;
  bool lengthHalt = false;
  bool mode = false;
  int timerPeriod = 4;
  int timer = 0;
  int length = 0;
  int shift = 1;

  int get output {
    if (!enabled || length == 0 || (shift & 1) != 0) return 0;
    return envelope.output;
  }

  void writeControl(int value) {
    lengthHalt = (value & 0x20) != 0;
    envelope.writeControl(value);
    envelope.loop = lengthHalt;
  }

  void writePeriod(int value) {
    mode = (value & 0x80) != 0;
    timerPeriod = _noisePeriodTable[value & 0x0F];
  }

  void writeLength(int value) {
    length = _lengthTable[(value >> 3) & 0x1F];
    envelope.start = true;
  }

  void clockTimer() {
    if (timer > 0) {
      timer--;
    } else {
      timer = timerPeriod;
      final bit =
          (shift & 1) ^ (mode ? ((shift >> 6) & 1) : ((shift >> 1) & 1));
      shift = (shift >> 1) | (bit << 14);
    }
  }

  void clockEnvelope() {
    envelope.clock();
  }

  void clockLength() {
    if (length > 0 && !lengthHalt) length--;
  }
}

class _Dmc {
  _Dmc(this.apu);

  final Apu apu;

  bool enabled = false;
  bool irqEnabled = false;
  bool loop = false;
  bool irqFlag = false;
  int timerPeriod = 428;
  int timer = 0;
  int outputLevel = 0;
  int sampleAddress = 0xC000;
  int sampleLength = 1;
  int currentAddress = 0xC000;
  int bytesRemaining = 0;
  int shiftRegister = 0;
  int bitsRemaining = 0;
  bool silence = true;

  int get output => silence ? 0 : outputLevel;

  void writeControl(int value) {
    irqEnabled = (value & 0x80) != 0;
    loop = (value & 0x40) != 0;
    timerPeriod = _dmcPeriodTable[value & 0x0F];
    if (!irqEnabled) irqFlag = false;
  }

  void writeLevel(int value) {
    outputLevel = value & 0x7F;
  }

  void writeSampleAddress(int value) {
    sampleAddress = 0xC000 | ((value & 0xFF) << 6);
  }

  void writeSampleLength(int value) {
    sampleLength = ((value & 0xFF) << 4) + 1;
  }

  void restart() {
    currentAddress = sampleAddress;
    bytesRemaining = sampleLength;
  }

  void clockTimer() {
    if (!enabled) return;
    if (timer > 0) {
      timer--;
      return;
    }
    timer = timerPeriod;
    if (bitsRemaining == 0) {
      if (bytesRemaining == 0) {
        if (loop) {
          restart();
        } else if (irqEnabled) {
          irqFlag = true;
        }
        return;
      }
      shiftRegister = apu.readMemory(currentAddress);
      currentAddress = (currentAddress + 1) & 0xFFFF;
      if (currentAddress < 0x8000) currentAddress = 0x8000;
      bytesRemaining--;
      bitsRemaining = 8;
    }
    if ((shiftRegister & 1) != 0) {
      if (outputLevel <= 125) outputLevel += 2;
    } else if (outputLevel >= 2) {
      outputLevel -= 2;
    }
    silence = false;
    shiftRegister >>= 1;
    bitsRemaining--;
  }
}
