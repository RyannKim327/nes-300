import 'dart:io';
import 'dart:typed_data';

import 'package:nes300/nes/cartridge.dart';
import 'package:nes300/nes/controller.dart';
import 'package:nes300/nes/nes.dart';

void main(List<String> args) {
  final path = args[0];
  final outPrefix = args[1];
  final frames = int.parse(args.length > 2 ? args[2] : '120');
  final bytes = File(path).readAsBytesSync();
  final cart = Cartridge.fromBytes(Uint8List.fromList(bytes), name: path);
  final nes = Nes(cart)..reset();

  for (var f = 0; f < frames; f++) {
    final buttons = _input(f);
    nes.controller1.setButtons(buttons);
    nes.runFrame();
    if (f % 60 == 0 || f == frames - 1) {
      _writePpm('$outPrefix-$f.ppm', nes.bus.ppu.framebuffer);
    }
  }
  stdout.writeln('mapper=${cart.mapperNumber} prg=${cart.prg.length} chr=${cart.chr.length} chrRam=${cart.chrRam} mirroring=${cart.mirroring}');
}

int _input(int f) {
  var b = 0;
  if (f >= 30 && f < 35) b |= Controller.buttonStart;
  if (f >= 150 && f < 155) b |= Controller.buttonStart;
  if (f >= 260 && f < 265) b |= Controller.buttonA;
  if (f >= 300 && f < 400) b |= Controller.buttonRight;
  if (f >= 400 && f < 430) b |= Controller.buttonA;
  if (f >= 430 && f < 530) b |= Controller.buttonDown;
  return b;
}

void _writePpm(String path, Uint8List fb) {
  final header = 'P6\n256 240\n255\n';
  final data = Uint8List(256 * 240 * 3);
  var j = 0;
  for (var i = 0; i < 256 * 240; i++) {
    data[j++] = fb[i * 4];
    data[j++] = fb[i * 4 + 1];
    data[j++] = fb[i * 4 + 2];
  }
  final sink = File(path).openSync(mode: FileMode.write);
  sink.writeFromSync(header.codeUnits);
  sink.writeFromSync(data);
  sink.closeSync();
}
