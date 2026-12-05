import 'dart:typed_data';

import 'package:flutter_soloud/flutter_soloud.dart';

class NesAudio {
  static const int sampleRate = 44100;

  final List<int> _pending = [];
  AudioSource? _source;
  SoundHandle? _handle;
  bool _ready = false;
  bool _failed = false;

  bool get failed => _failed;

  Future<void> start() async {
    if (_ready || _failed) return;
    try {
      final soloud = SoLoud.instance;
      if (!soloud.isInitialized) {
        await soloud.init(
          sampleRate: sampleRate,
          channels: Channels.mono,
          bufferSize: 1024,
        );
      }
      final source = soloud.setBufferStream(
        maxBufferSizeDuration: const Duration(seconds: 2),
        bufferingType: BufferingType.released,
        bufferingTimeNeeds: 0.1,
        sampleRate: sampleRate,
        channels: Channels.mono,
        format: BufferType.s16le,
      );
      _source = source;
      _handle = soloud.play(source);
      _ready = true;
    } catch (_) {
      _failed = true;
    }
  }

  void addSamples(List<int> samples) {
    if (!_ready || samples.isEmpty) return;
    _pending.addAll(samples);
    if (_pending.length < 2048) return;
    final data = Int16List.fromList(_pending);
    _pending.clear();
    try {
      SoLoud.instance.addAudioDataStream(
        _source!,
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      );
    } catch (_) {}
  }

  Future<void> stop() async {
    if (!_ready) return;
    _ready = false;
    final handle = _handle;
    final source = _source;
    _handle = null;
    _source = null;
    try {
      if (handle != null) await SoLoud.instance.stop(handle);
      if (source != null) await SoLoud.instance.disposeSource(source);
    } catch (_) {}
  }
}
