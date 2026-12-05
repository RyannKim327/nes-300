import 'bus.dart';
import 'cartridge.dart';
import 'controller.dart';

class Nes {
  Nes(this.cartridge) : bus = NesBus(cartridge);

  final Cartridge cartridge;
  final NesBus bus;

  Controller get controller1 => bus.controller1;
  Controller get controller2 => bus.controller2;

  void reset() {
    bus.reset();
  }

  List<int> takeAudioSamples() => bus.apu.takeSamples();

  void runFrame() {
    final targetFrame = bus.ppu.frame + 1;
    while (bus.ppu.frame < targetFrame) {
      step();
    }
  }

  void step() {
    bus.takeCpuBusCycles();
    final cycles = bus.cpu.step();
    final busCycles = bus.takeCpuBusCycles();
    bus.apu.step(cycles);
    final remaining = cycles - busCycles;
    if (remaining > 0) {
      bus.ppu.step(remaining * 3);
    }
    bus.cart.cpuCycle(cycles);
    if (bus.ppu.nmi && (bus.ppu.totalCycles - bus.ppu.nmiSetCycle) >= 3) {
      bus.ppu.nmi = false;
      bus.cpu.nmi();
    }
    bus.cpu.irqLine = bus.cart.irq || bus.apu.irq;
  }
}
