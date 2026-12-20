import 'dart:async';
import 'dart:math' as math;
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
import '../widgets/on_screen_controls.dart';
import '../widgets/video_frame.dart';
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
  static const int _height = 240;
  static const int _cropTop = 0;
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
  double _gestureStartScale = 1;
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
      return AnalogStick(onChanged: _setButton);
    }
    return DPad(onChanged: _setButton);
  }

  Widget _abPad() {
    final gap = ControlSettings.instance.actionGap;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        PadButton(
          label: 'B',
          onChanged: (pressed) => _setButton(Controller.buttonB, pressed),
        ),
        SizedBox(width: gap),
        PadButton(
          label: 'A',
          onChanged: (pressed) => _setButton(Controller.buttonA, pressed),
        ),
      ],
    );
  }

  Widget _selectStartPad() {
    final gap = ControlSettings.instance.selectStartGap;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        PadButton(
          label: 'MODE',
          width: 74,
          height: 32,
          onChanged: (pressed) => _setButton(Controller.buttonSelect, pressed),
        ),
        SizedBox(width: gap),
        PadButton(
          label: 'START',
          width: 74,
          height: 32,
          onChanged: (pressed) => _setButton(Controller.buttonStart, pressed),
        ),
      ],
    );
  }

  Widget _turboPad() {
    final gap = ControlSettings.instance.turboGap;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        PadButton(
          label: 'B',
          idleColor: const Color(0xFFB71C1C),
          activeColor: const Color(0xFFFF5252),
          foregroundColor: Colors.white,
          activeForegroundColor: Colors.white,
          onChanged: _setPadTurboB,
        ),
        SizedBox(width: gap),
        PadButton(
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

  Widget _cluster({
    required Size canvas,
    required Offset center,
    required Size box,
    required double scale,
    required Widget child,
    required void Function(Offset) onMoved,
    required void Function(double) onScaled,
  }) {
    final scaledBox = Size(box.width * scale, box.height * scale);
    final topLeft = _topLeft(center, canvas, scaledBox);
    final content = Center(
      child: Transform.scale(scale: scale, child: child),
    );

    return Positioned(
      left: topLeft.dx,
      top: topLeft.dy,
      width: scaledBox.width,
      height: scaledBox.height,
      child: _editingLayout
          ? GestureDetector(
              behavior: HitTestBehavior.opaque,
              onScaleStart: (_) => _gestureStartScale = scale,
              onScaleUpdate: (details) {
                final maxScale = math.max(
                  ControlSettings.minControlScale,
                  math.min(
                    ControlSettings.maxControlScale,
                    math.min(
                      canvas.width / box.width,
                      canvas.height / box.height,
                    ),
                  ),
                );
                final nextScale = (_gestureStartScale * details.scale)
                    .clamp(ControlSettings.minControlScale, maxScale)
                    .toDouble();
                if ((nextScale - scale).abs() > 0.001) onScaled(nextScale);
                _dragCluster(
                  center,
                  details.focalPointDelta,
                  canvas,
                  scaledBox,
                  onMoved,
                );
              },
              onScaleEnd: (_) => ControlSettings.instance.savePositions(),
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Colors.black.withAlpha(40),
                    border: Border.all(color: Colors.white54, width: 2),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: content,
                ),
              ),
            )
          : content,
    );
  }

  Widget _layoutTemplate() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final frame = videoFrameFor(constraints.biggest);
        final video = frame.video;
        return Stack(
          children: [
            VideoBezel(frame: frame),
            Positioned.fromRect(
              rect: video,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: const Color(0xFF101010),
                    border: Border.all(color: Colors.white24, width: 2),
                  ),
                  child: Center(
                    child: Image.asset(
                      'assets/branding/logo.png',
                      width: video.width,
                      height: video.height,
                      fit: BoxFit.contain,
                      errorBuilder: (context, error, stackTrace) => const Icon(
                        Icons.videogame_asset,
                        size: 96,
                        color: Colors.white24,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              left: video.left + 10,
              top: video.top + 8,
              child: Text(
                'VIDEO AREA',
                style: TextStyle(
                  color: Colors.white.withAlpha(120),
                  fontSize: 11,
                  letterSpacing: 1.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildControls() {
    final settings = ControlSettings.instance;
    const navBox = Size(152, 152);
    final actionBox = Size(math.max(118.0, 44.0 * 2 + settings.actionGap), 60);
    final selectStartBox = Size(
      math.max(174.0, 74.0 * 2 + settings.selectStartGap),
      48,
    );
    final turboBox = Size(math.max(118.0, 44.0 * 2 + settings.turboGap), 60);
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
                final orientation = canvas.width >= canvas.height
                    ? Orientation.landscape
                    : Orientation.portrait;
                settings.updateLayoutOrientation(orientation);
                return Stack(
                  children: [
                    _cluster(
                      canvas: canvas,
                      center: settings.navCenter,
                      box: navBox,
                      scale: settings.navScale,
                      child: _directionPad(),
                      onMoved: settings.setNavCenter,
                      onScaled: settings.setNavScale,
                    ),
                    _cluster(
                      canvas: canvas,
                      center: settings.actionCenter,
                      box: actionBox,
                      scale: settings.actionScale,
                      child: _abPad(),
                      onMoved: settings.setActionCenter,
                      onScaled: settings.setActionScale,
                    ),
                    _cluster(
                      canvas: canvas,
                      center: settings.selectStartCenter,
                      box: selectStartBox,
                      scale: settings.selectStartScale,
                      child: _selectStartPad(),
                      onMoved: settings.setSelectStartCenter,
                      onScaled: settings.setSelectStartScale,
                    ),
                    if (showTurbo)
                      _cluster(
                        canvas: canvas,
                        center: settings.turboCenter,
                        box: turboBox,
                        scale: settings.turboScale,
                        child: _turboPad(),
                        onMoved: settings.setTurboCenter,
                        onScaled: settings.setTurboScale,
                      ),
                    if (_editingLayout)
                      Positioned(
                        top: orientation == Orientation.portrait ? 50 : 35,
                        left: 0,
                        right: 0,
                        child: Center(
                          child: Material(
                            color: Colors.black.withAlpha(180),
                            borderRadius: BorderRadius.circular(20),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 8,
                                  ),
                                  child: Text(
                                    'Drag to move · pinch to resize (${orientation == Orientation.portrait ? 'Portrait' : 'Landscape'})',
                                    style: const TextStyle(color: Colors.white),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                TextButton(
                                  onPressed: _finishEditing,
                                  child: const Text('Done'),
                                ),
                              ],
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
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final frame = videoFrameFor(constraints.biggest);
                      final showVideo =
                          !_editingLayout && _error == null && _screen != null;
                      return Stack(
                        children: [
                          if (showVideo) VideoBezel(frame: frame),
                          if (_editingLayout)
                            _layoutTemplate()
                          else if (_error != null)
                            Center(
                              child: Padding(
                                padding: const EdgeInsets.all(24),
                                child: Text(
                                  _error!,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: Colors.redAccent,
                                  ),
                                ),
                              ),
                            )
                          else
                            Positioned.fromRect(
                              rect: frame.video,
                              child: RepaintBoundary(
                                child: _screen == null
                                    ? const Center(
                                        child: CircularProgressIndicator(),
                                      )
                                    : RawImage(
                                        image: _screen,
                                        fit: BoxFit.fill,
                                        filterQuality: FilterQuality.none,
                                      ),
                              ),
                            ),
                        ],
                      );
                    },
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
