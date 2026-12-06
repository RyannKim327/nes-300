import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../audio/nes_audio.dart';
import '../data/control_settings.dart';
import '../data/games.dart';
import '../nes/cartridge.dart';
import '../nes/controller.dart';
import '../nes/nes.dart';
import 'control_settings_screen.dart';

class EmulatorScreen extends StatefulWidget {
  const EmulatorScreen({super.key, required this.game});

  final Game game;

  @override
  State<EmulatorScreen> createState() => _EmulatorScreenState();
}

class _EmulatorScreenState extends State<EmulatorScreen>
    with SingleTickerProviderStateMixin {
  static const int _frameMicros = 16639;
  static const int _width = 256;
  static const int _height = 224;
  static const int _cropTop = 8;
  static const Duration _autoHideDelay = Duration(seconds: 4);
  static const Duration _exitConfirmDelay = Duration(seconds: 2);

  late final Ticker _ticker;
  final Uint8List _pixels = Uint8List(_width * _height * 4);
  final NesAudio _audio = NesAudio();
  Nes? _nes;
  ui.Image? _screen;
  String? _error;
  bool _decoding = false;
  bool _overlaysVisible = true;
  Duration? _lastTick;
  int _accumulatorUs = 0;
  bool _turboA = false;
  bool _turboB = false;
  bool _padTurboA = false;
  bool _padTurboB = false;
  bool _turboPhase = false;
  int _turboCounter = 0;
  bool _editingLayout = false;
  Timer? _autoHideTimer;
  ControlsVisibility _lastVisibility = ControlsVisibility.show;
  DateTime? _lastBackPress;
  bool _allowPop = false;

  bool get _mobile =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  @override
  void initState() {
    super.initState();
    final settings = ControlSettings.instance;
    _lastVisibility = settings.visibility;
    _overlaysVisible = settings.visibility != ControlsVisibility.hidden;
    _ticker = createTicker(_onTick);
    settings.addListener(_onSettingsChanged);
    if (_mobile) {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    }
    _scheduleAutoHide();
    _load();
  }

  void _onSettingsChanged() {
    if (!mounted) return;
    final visibility = ControlSettings.instance.visibility;
    if (visibility != _lastVisibility) {
      _lastVisibility = visibility;
      _autoHideTimer?.cancel();
      setState(() {
        _overlaysVisible = visibility != ControlsVisibility.hidden;
      });
      _scheduleAutoHide();
    } else {
      setState(() {});
    }
  }

  Future<void> _load() async {
    try {
      final data = await rootBundle.load(widget.game.asset);
      final bytes = data.buffer.asUint8List(
        data.offsetInBytes,
        data.lengthInBytes,
      );
      final cartridge = Cartridge.fromBytes(bytes, name: widget.game.title);
      final nes = Nes(cartridge)..reset();
      await _audio.start();
      if (!mounted) return;
      setState(() => _nes = nes);
      _ticker.start();
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = 'Failed to load game:\n$error');
    }
  }

  void _onTick(Duration elapsed) {
    final nes = _nes;
    if (nes == null) return;

    final last = _lastTick;
    _lastTick = elapsed;
    if (last == null) {
      _accumulatorUs = _frameMicros;
    } else {
      var deltaUs = (elapsed - last).inMicroseconds;
      if (deltaUs < 0) deltaUs = 0;
      if (deltaUs > 100000) deltaUs = _frameMicros;
      _accumulatorUs += deltaUs;
    }

    var frames = 0;
    while (_accumulatorUs >= _frameMicros && frames < 3) {
      _accumulatorUs -= _frameMicros;
      _updateTurbo();
      nes.runFrame();
      _audio.addSamples(nes.takeAudioSamples());
      frames++;
    }
    if (_accumulatorUs > _frameMicros * 4) {
      _accumulatorUs = _frameMicros;
    }
    if (frames > 0) _present();
  }

  void _present() {
    if (_decoding) return;
    final source = _nes!.bus.ppu.framebuffer;
    const rowBytes = _width * 4;
    for (var y = 0; y < _height; y++) {
      final sourceStart = ((y + _cropTop) * _width) * 4;
      final targetStart = y * rowBytes;
      _pixels.setRange(
        targetStart,
        targetStart + rowBytes,
        source,
        sourceStart,
      );
    }
    _decoding = true;
    ui.decodeImageFromPixels(
      _pixels,
      _width,
      _height,
      ui.PixelFormat.rgba8888,
      (image) {
        _decoding = false;
        if (!mounted) {
          image.dispose();
          return;
        }
        final old = _screen;
        setState(() => _screen = image);
        if (old != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
        }
      },
    );
  }

  void _setButton(int button, bool pressed) {
    _noteInteraction();
    _nes?.controller1.setButton(button, pressed);
  }

  void _noteInteraction() {
    if (!mounted) return;
    if (ControlSettings.instance.visibility != ControlsVisibility.autoHide) {
      return;
    }
    if (!_overlaysVisible || _editingLayout) return;
    _scheduleAutoHide();
  }

  void _scheduleAutoHide() {
    _autoHideTimer?.cancel();
    if (!mounted || _editingLayout || !_overlaysVisible) return;
    if (ControlSettings.instance.visibility != ControlsVisibility.autoHide) {
      return;
    }
    _autoHideTimer = Timer(_autoHideDelay, () {
      if (!mounted) return;
      if (ControlSettings.instance.visibility != ControlsVisibility.autoHide) {
        return;
      }
      if (!_overlaysVisible) return;
      setState(() => _overlaysVisible = false);
    });
  }

  void _updateTurbo() {
    final turboA = _turboA || _padTurboA;
    final turboB = _turboB || _padTurboB;
    if (!turboA && !turboB) return;
    if (++_turboCounter >= 2) {
      _turboCounter = 0;
      _turboPhase = !_turboPhase;
    }
    if (turboA) _setButton(Controller.buttonA, _turboPhase);
    if (turboB) _setButton(Controller.buttonB, _turboPhase);
  }

  void _setPadTurboA(bool pressed) {
    _padTurboA = pressed;
    if (pressed) {
      _turboPhase = true;
      _turboCounter = 0;
    } else if (!_turboA) {
      _setButton(Controller.buttonA, false);
    }
  }

  void _setPadTurboB(bool pressed) {
    _padTurboB = pressed;
    if (pressed) {
      _turboPhase = true;
      _turboCounter = 0;
    } else if (!_turboB) {
      _setButton(Controller.buttonB, false);
    }
  }

  int? _buttonFor(LogicalKeyboardKey key) {
    if (key == LogicalKeyboardKey.arrowUp || key == LogicalKeyboardKey.keyW) {
      return Controller.buttonUp;
    }
    if (key == LogicalKeyboardKey.arrowDown || key == LogicalKeyboardKey.keyS) {
      return Controller.buttonDown;
    }
    if (key == LogicalKeyboardKey.arrowLeft || key == LogicalKeyboardKey.keyA) {
      return Controller.buttonLeft;
    }
    if (key == LogicalKeyboardKey.arrowRight ||
        key == LogicalKeyboardKey.keyD) {
      return Controller.buttonRight;
    }
    if (key == LogicalKeyboardKey.keyK) return Controller.buttonA;
    if (key == LogicalKeyboardKey.keyJ) return Controller.buttonB;
    if (key == LogicalKeyboardKey.enter) return Controller.buttonStart;
    if (key == LogicalKeyboardKey.shiftLeft ||
        key == LogicalKeyboardKey.shiftRight) {
      return Controller.buttonSelect;
    }
    return null;
  }

  void _exitNow() {
    if (!mounted) return;
    if (_allowPop) {
      Navigator.of(context).pop();
      return;
    }
    setState(() => _allowPop = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.of(context).pop();
    });
  }

  void _handleBackPress() {
    if (_editingLayout) {
      _finishEditing();
      return;
    }
    final now = DateTime.now();
    final last = _lastBackPress;
    if (last != null && now.difference(last) < _exitConfirmDelay) {
      _lastBackPress = null;
      _exitNow();
      return;
    }
    _lastBackPress = now;
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('Press back again to exit'),
          duration: _exitConfirmDelay,
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  KeyEventResult _handleKey(FocusNode node, KeyEvent event) {
    if (event.logicalKey == LogicalKeyboardKey.escape) {
      if (event is! KeyUpEvent) _handleBackPress();
      return KeyEventResult.handled;
    }
    final pressed = event is! KeyUpEvent;
    if (event.logicalKey == LogicalKeyboardKey.keyI) {
      _noteInteraction();
      _turboA = pressed;
      if (pressed) {
        _turboPhase = true;
        _turboCounter = 0;
      } else if (!_padTurboA) {
        _setButton(Controller.buttonA, false);
      }
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.keyU) {
      _noteInteraction();
      _turboB = pressed;
      if (pressed) {
        _turboPhase = true;
        _turboCounter = 0;
      } else if (!_padTurboB) {
        _setButton(Controller.buttonB, false);
      }
      return KeyEventResult.handled;
    }
    final button = _buttonFor(event.logicalKey);
    if (button == null) return KeyEventResult.ignored;
    _setButton(button, pressed);
    return KeyEventResult.handled;
  }

  void _handleSurfaceTap() {
    if (ControlSettings.instance.visibility == ControlsVisibility.show) {
      return;
    }
    setState(() => _overlaysVisible = !_overlaysVisible);
    _scheduleAutoHide();
  }

  Future<void> _openSettings() async {
    _autoHideTimer?.cancel();
    final edit = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (context) =>
            const ControlSettingsScreen(allowLayoutEdit: true),
      ),
    );
    if (!mounted) return;
    if (edit == true) {
      setState(() {
        _editingLayout = true;
        _overlaysVisible = true;
      });
    }
    _scheduleAutoHide();
  }

  void _startEditing() {
    _autoHideTimer?.cancel();
    setState(() {
      _editingLayout = true;
      _overlaysVisible = true;
    });
  }

  void _finishEditing() {
    ControlSettings.instance.savePositions();
    setState(() => _editingLayout = false);
    _scheduleAutoHide();
  }

  Offset _topLeft(Offset center, Size canvas, Size box) {
    final halfW = box.width / 2;
    final halfH = box.height / 2;
    final maxX = (canvas.width - halfW)
        .clamp(halfW, double.infinity)
        .toDouble();
    final maxY = (canvas.height - halfH)
        .clamp(halfH, double.infinity)
        .toDouble();
    final cx = (center.dx * canvas.width).clamp(halfW, maxX).toDouble();
    final cy = (center.dy * canvas.height).clamp(halfH, maxY).toDouble();
    return Offset(cx - halfW, cy - halfH);
  }

  void _dragCluster(
    Offset center,
    Offset delta,
    Size canvas,
    Size box,
    void Function(Offset) update,
  ) {
    final minX = box.width / 2 / canvas.width;
    final maxX = 1 - minX;
    final minY = box.height / 2 / canvas.height;
    final maxY = 1 - minY;
    final nx = maxX <= minX
        ? minX
        : (center.dx + delta.dx / canvas.width).clamp(minX, maxX).toDouble();
    final ny = maxY <= minY
        ? minY
        : (center.dy + delta.dy / canvas.height).clamp(minY, maxY).toDouble();
    update(Offset(nx, ny));
  }

  Widget _directionPad() {
    if (ControlSettings.instance.dpadStyle == DpadStyle.analog) {
      return _AnalogStick(onChanged: _setButton);
    }
    return _DPad(onChanged: _setButton);
  }

  Widget _abPad() {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _PadButton(
          label: 'B',
          onChanged: (pressed) => _setButton(Controller.buttonB, pressed),
        ),
        const SizedBox(width: 14),
        _PadButton(
          label: 'A',
          onChanged: (pressed) => _setButton(Controller.buttonA, pressed),
        ),
      ],
    );
  }

  Widget _selectStartPad() {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _PadButton(
          label: 'SELECT',
          width: 74,
          height: 32,
          onChanged: (pressed) => _setButton(Controller.buttonSelect, pressed),
        ),
        const SizedBox(width: 14),
        _PadButton(
          label: 'START',
          width: 74,
          height: 32,
          onChanged: (pressed) => _setButton(Controller.buttonStart, pressed),
        ),
      ],
    );
  }

  Widget _turboPad() {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _PadButton(
          label: 'B',
          idleColor: const Color(0xFFB71C1C),
          activeColor: const Color(0xFFFF5252),
          foregroundColor: Colors.white,
          activeForegroundColor: Colors.white,
          onChanged: _setPadTurboB,
        ),
        const SizedBox(width: 14),
        _PadButton(
          label: 'A',
          idleColor: const Color(0xFFB71C1C),
          activeColor: const Color(0xFFFF5252),
          foregroundColor: Colors.white,
          activeForegroundColor: Colors.white,
          onChanged: _setPadTurboA,
        ),
      ],
    );
  }

  Widget _movable({
    required void Function(DragUpdateDetails) onDrag,
    required Widget child,
  }) {
    if (!_editingLayout) return child;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onPanUpdate: onDrag,
      onPanEnd: (_) => ControlSettings.instance.savePositions(),
      child: IgnorePointer(
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: Colors.black.withAlpha(40),
            border: Border.all(color: Colors.white54, width: 2),
            borderRadius: BorderRadius.circular(16),
          ),
          child: child,
        ),
      ),
    );
  }

  Widget _cluster({
    required Size canvas,
    required Offset center,
    required Size box,
    required Widget child,
    required void Function(Offset) onMoved,
  }) {
    final topLeft = _topLeft(center, canvas, box);
    return Positioned(
      left: topLeft.dx,
      top: topLeft.dy,
      width: box.width,
      height: box.height,
      child: _movable(
        onDrag: (details) =>
            _dragCluster(center, details.delta, canvas, box, onMoved),
        child: Center(child: child),
      ),
    );
  }

  Widget _buildControls() {
    final settings = ControlSettings.instance;
    const navBox = Size(152, 152);
    const actionBox = Size(118, 60);
    const selectStartBox = Size(174, 48);
    const turboBox = Size(118, 60);
    final showTurbo = settings.showTurbo;
    return Positioned.fill(
      child: IgnorePointer(
        ignoring: !_overlaysVisible,
        child: AnimatedOpacity(
          opacity: _overlaysVisible ? 1 : 0,
          duration: const Duration(milliseconds: 180),
          child: SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final canvas = constraints.biggest;
                return Stack(
                  children: [
                    _cluster(
                      canvas: canvas,
                      center: settings.navCenter,
                      box: navBox,
                      child: _directionPad(),
                      onMoved: settings.setNavCenter,
                    ),
                    _cluster(
                      canvas: canvas,
                      center: settings.actionCenter,
                      box: actionBox,
                      child: _abPad(),
                      onMoved: settings.setActionCenter,
                    ),
                    _cluster(
                      canvas: canvas,
                      center: settings.selectStartCenter,
                      box: selectStartBox,
                      child: _selectStartPad(),
                      onMoved: settings.setSelectStartCenter,
                    ),
                    if (showTurbo)
                      _cluster(
                        canvas: canvas,
                        center: settings.turboCenter,
                        box: turboBox,
                        child: _turboPad(),
                        onMoved: settings.setTurboCenter,
                      ),
                    if (_editingLayout)
                      Positioned(
                        top: 8,
                        left: 0,
                        right: 0,
                        child: Center(
                          child: Material(
                            color: Colors.black.withAlpha(180),
                            borderRadius: BorderRadius.circular(20),
                            child: const Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 8,
                              ),
                              child: Text(
                                'Drag each group to reposition',
                                style: TextStyle(color: Colors.white),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _autoHideTimer?.cancel();
    ControlSettings.instance.removeListener(_onSettingsChanged);
    _ticker.dispose();
    _audio.stop();
    _screen?.dispose();
    if (_mobile) {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: PopScope(
        canPop: _allowPop,
        onPopInvokedWithResult: (didPop, result) {
          if (didPop) return;
          _handleBackPress();
        },
        child: Focus(
          autofocus: true,
          onKeyEvent: _handleKey,
          child: Stack(
            fit: StackFit.expand,
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _editingLayout ? null : _handleSurfaceTap,
                child: Container(
                  color: Colors.black,
                  child: _error != null
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Text(
                              _error!,
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: Colors.redAccent),
                            ),
                          ),
                        )
                      : RepaintBoundary(
                          child: _screen == null
                              ? const Center(child: CircularProgressIndicator())
                              : RawImage(
                                  image: _screen,
                                  fit: BoxFit.contain,
                                  filterQuality: FilterQuality.none,
                                ),
                        ),
                ),
              ),
            ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: IgnorePointer(
                ignoring: !_overlaysVisible,
                child: AnimatedOpacity(
                  opacity: _overlaysVisible ? 1 : 0,
                  duration: const Duration(milliseconds: 180),
                  child: Container(
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Colors.black87, Colors.transparent],
                      ),
                    ),
                    child: SafeArea(
                      bottom: false,
                      child: Row(
                        children: [
                          IconButton(
                            onLongPress: _exitNow,
                            onPressed: _handleBackPress,
                            icon: const Icon(Icons.arrow_back),
                            color: Colors.white,
                            tooltip: 'Back',
                          ),
                          Expanded(
                            child: Text(
                              widget.game.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: Colors.white),
                            ),
                          ),
                          IconButton(
                            onPressed: _openSettings,
                            icon: const Icon(Icons.tune),
                            color: Colors.white,
                            tooltip: 'Control settings',
                          ),
                          IconButton(
                            onPressed: _editingLayout
                                ? _finishEditing
                                : _startEditing,
                            icon: Icon(
                              _editingLayout ? Icons.check : Icons.open_with,
                            ),
                            color: Colors.white,
                            tooltip: _editingLayout
                                ? 'Done moving controls'
                                : 'Move controls',
                          ),
                          IconButton(
                            onPressed: _nes == null
                                ? null
                                : () {
                                    _noteInteraction();
                                    _nes!.reset();
                                  },
                            icon: const Icon(Icons.refresh),
                            color: Colors.white,
                            tooltip: 'Reset',
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            _buildControls(),
          ],
        ),
        ),
      ),
    );
  }
}

class _DPad extends StatefulWidget {
  const _DPad({required this.onChanged});

  final void Function(int button, bool pressed) onChanged;

  @override
  State<_DPad> createState() => _DPadState();
}

class _DPadState extends State<_DPad> {
  static const double _size = 132;
  static const double _deadZone = 10;

  static const List<int> _directions = [
    Controller.buttonUp,
    Controller.buttonDown,
    Controller.buttonLeft,
    Controller.buttonRight,
  ];

  int _active = 0;
  int? _pointer;

  void _update(Offset local) {
    final dx = local.dx - _size / 2;
    final dy = local.dy - _size / 2;
    var next = 0;
    if (dx < -_deadZone) next |= Controller.buttonLeft;
    if (dx > _deadZone) next |= Controller.buttonRight;
    if (dy < -_deadZone) next |= Controller.buttonUp;
    if (dy > _deadZone) next |= Controller.buttonDown;
    _apply(next);
  }

  void _apply(int next) {
    final changed = _active ^ next;
    if (changed == 0) return;
    for (final button in _directions) {
      if ((changed & button) != 0) {
        widget.onChanged(button, (next & button) != 0);
      }
    }
    setState(() => _active = next);
  }

  void _release() {
    _pointer = null;
    _apply(0);
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (event) {
        _pointer = event.pointer;
        _update(event.localPosition);
      },
      onPointerMove: (event) {
        if (event.pointer == _pointer) _update(event.localPosition);
      },
      onPointerUp: (event) {
        if (event.pointer == _pointer) _release();
      },
      onPointerCancel: (event) {
        if (event.pointer == _pointer) _release();
      },
      child: SizedBox(
        width: _size,
        height: _size,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _PadButton(
              icon: Icons.keyboard_arrow_up,
              active: (_active & Controller.buttonUp) != 0,
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _PadButton(
                  icon: Icons.keyboard_arrow_left,
                  active: (_active & Controller.buttonLeft) != 0,
                ),
                const SizedBox(width: 44),
                _PadButton(
                  icon: Icons.keyboard_arrow_right,
                  active: (_active & Controller.buttonRight) != 0,
                ),
              ],
            ),
            _PadButton(
              icon: Icons.keyboard_arrow_down,
              active: (_active & Controller.buttonDown) != 0,
            ),
          ],
        ),
      ),
    );
  }
}

class _AnalogStick extends StatefulWidget {
  const _AnalogStick({required this.onChanged});

  final void Function(int button, bool pressed) onChanged;

  @override
  State<_AnalogStick> createState() => _AnalogStickState();
}

class _AnalogStickState extends State<_AnalogStick> {
  static const double _size = 140;
  static const double _knob = 60;
  static const List<int> _directions = [
    Controller.buttonUp,
    Controller.buttonDown,
    Controller.buttonLeft,
    Controller.buttonRight,
  ];

  int _active = 0;
  Offset _knobOffset = Offset.zero;
  int? _pointer;

  void _update(Offset local) {
    final center = Offset(_size / 2, _size / 2);
    var d = local - center;
    final maxTravel = (_size - _knob) / 2 + 8;
    final distance = d.distance;
    if (distance > maxTravel && distance > 0) {
      d = d * (maxTravel / distance);
    }

    final threshold = _size * 0.18;
    var next = 0;
    if (d.dx < -threshold) next |= Controller.buttonLeft;
    if (d.dx > threshold) next |= Controller.buttonRight;
    if (d.dy < -threshold) next |= Controller.buttonUp;
    if (d.dy > threshold) next |= Controller.buttonDown;

    final changed = _active ^ next;
    if (changed != 0) {
      for (final button in _directions) {
        if ((changed & button) != 0) {
          widget.onChanged(button, (next & button) != 0);
        }
      }
    }
    setState(() {
      _knobOffset = d;
      _active = next;
    });
  }

  void _release() {
    _pointer = null;
    if (_active != 0) {
      for (final button in _directions) {
        if ((_active & button) != 0) widget.onChanged(button, false);
      }
    }
    setState(() {
      _active = 0;
      _knobOffset = Offset.zero;
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (event) {
        _pointer = event.pointer;
        _update(event.localPosition);
      },
      onPointerMove: (event) {
        if (event.pointer == _pointer) _update(event.localPosition);
      },
      onPointerUp: (event) {
        if (event.pointer == _pointer) _release();
      },
      onPointerCancel: (event) {
        if (event.pointer == _pointer) _release();
      },
      child: SizedBox(
        width: _size,
        height: _size,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Container(
              width: _size,
              height: _size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: scheme.surfaceContainerHighest.withAlpha(140),
                border: Border.all(color: Colors.white24, width: 2),
              ),
            ),
            Transform.translate(
              offset: _knobOffset,
              child: Container(
                width: _knob,
                height: _knob,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _active != 0
                      ? scheme.primary
                      : scheme.surfaceContainerHighest,
                  border: Border.all(color: Colors.white30, width: 2),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PadButton extends StatelessWidget {
  const _PadButton({
    this.icon,
    this.label,
    this.width = 44,
    this.height = 44,
    this.active = false,
    this.idleColor,
    this.activeColor,
    this.foregroundColor,
    this.activeForegroundColor,
    this.onChanged,
  });

  final IconData? icon;
  final String? label;
  final double width;
  final double height;
  final bool active;
  final Color? idleColor;
  final Color? activeColor;
  final Color? foregroundColor;
  final Color? activeForegroundColor;
  final void Function(bool pressed)? onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = active
        ? (activeColor ?? scheme.primary)
        : (idleColor ?? scheme.surfaceContainerHighest);
    final foreground = active
        ? (activeForegroundColor ?? scheme.onPrimary)
        : (foregroundColor ?? scheme.onSurface);
    final content = Container(
      width: width,
      height: height,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.white24),
      ),
      child: icon != null
          ? Icon(icon, size: 28, color: foreground)
          : Text(
              label ?? '',
              style: TextStyle(
                color: foreground,
                fontSize: 13,
                fontWeight: FontWeight.bold,
              ),
            ),
    );
    final onChanged = this.onChanged;
    if (onChanged == null) return content;
    return Listener(
      onPointerDown: (_) => onChanged(true),
      onPointerUp: (_) => onChanged(false),
      onPointerCancel: (_) => onChanged(false),
      child: content,
    );
  }
}
