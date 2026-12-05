import 'dart:typed_data';

import 'apu.dart';
import 'cartridge.dart';
import 'controller.dart';
import 'cpu.dart';
import 'ppu.dart';

class NesBus {
  NesBus(this.cart) {
    apu = Apu(readMemory: read);
    ppu = Ppu(cart);
    cpu = Cpu(read: _cpuRead, write: _cpuWrite);
  }

  final Cartridge cart;
  final Controller controller1 = Controller();
  final Controller controller2 = Controller();
  final Uint8List ram = Uint8List(0x800);
  int _cpuBusCycles = 0;

  late final Apu apu;
  late final Cpu cpu;
  late final Ppu ppu;

  int takeCpuBusCycles() {
    final count = _cpuBusCycles;
    _cpuBusCycles = 0;
    return count;
  }

  int _cpuRead(int address) {
    _cpuBusCycles++;
    ppu.step(3);
    return read(address);
  }

  void _cpuWrite(int address, int value) {
    _cpuBusCycles++;
    ppu.step(3);
    write(address, value);
  }

  void reset() {
    ram.fillRange(0, ram.length, 0);
    _cpuBusCycles = 0;
    controller1.reset();
    controller2.reset();
    ppu.reset();
    apu.reset();
    cart.reset();
    cpu.reset();
  }

  int read(int address) {
    final addr = address & 0xFFFF;
    if (addr < 0x2000) {
      return ram[addr & 0x07FF];
    }
    if (addr < 0x4000) {
      return ppu.readRegister(addr & 0x07);
    }
    switch (addr) {
      case 0x4015:
        return apu.readStatus();
      case 0x4016:
        return 0x40 | controller1.read();
      case 0x4017:
        return 0x40 | controller2.read();
      default:
        break;
    }
    if (addr < 0x4020) return 0;
    if (addr < 0x8000) return cart.readCpu(addr);
    return cart.readPrg(addr);
  }

  void write(int address, int value) {
    final addr = address & 0xFFFF;
    final data = value & 0xFF;
    if (addr < 0x2000) {
      ram[addr & 0x07FF] = data;
      return;
    }
    if (addr < 0x4000) {
      ppu.writeRegister(addr & 0x07, data);
      return;
    }
    if (addr >= 0x4000 && addr <= 0x4013) {
      apu.write(addr, data);
      return;
    }
    switch (addr) {
      case 0x4014:
        final page = data << 8;
        for (var i = 0; i < 256; i++) {
          ppu.oam[i] = read(page + i);
        }
        cpu.stall(513);
        return;
      case 0x4015:
      case 0x4017:
        apu.write(addr, data);
        return;
      case 0x4016:
        controller1.write(data);
        controller2.write(data);
        return;
      default:
        break;
    }
    if (addr < 0x4020) return;
    cart.writeCpu(addr, data);
  }
}
