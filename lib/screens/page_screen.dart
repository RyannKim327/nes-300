import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/control_settings.dart';
import '../data/games.dart';
import '../nes/controller.dart';
import '../widgets/feedback_dialog.dart';
import '../widgets/on_screen_controls.dart';
import '../widgets/video_frame.dart';
import 'control_settings_screen.dart';
import 'emulator_screen.dart';

class PageScreen extends StatefulWidget {
  const PageScreen({super.key, required this.page});

  final int page;

  @override
  State<PageScreen> createState() => _PageScreenState();
}

class _PageScreenState extends State<PageScreen> {
  static const Duration _autoHideDelay = Duration(seconds: 4);

  late int _page = widget.page;
  int _selected = 0;
  final FocusNode _focusNode = FocusNode();
  bool _overlaysVisible = true;
  Timer? _autoHideTimer;
  ControlsVisibility _lastVisibility = ControlsVisibility.show;

  static final int _firstPage = pageCovers.keys.reduce((a, b) => a < b ? a : b);
  static final int _lastPage = pageCovers.keys.reduce((a, b) => a > b ? a : b);

  List<Game> get _pageGames =>
      games.where((game) => game.page == _page).toList()
        ..sort((a, b) => a.number.compareTo(b.number));

  @override
  void initState() {
    super.initState();
    final settings = ControlSettings.instance;
    _lastVisibility = settings.visibility;
    _overlaysVisible = settings.visibility != ControlsVisibility.hidden;
    settings.addListener(_onSettingsChanged);
    _scheduleAutoHide();
  }

  @override
  void dispose() {
    _autoHideTimer?.cancel();
    ControlSettings.instance.removeListener(_onSettingsChanged);
    _focusNode.dispose();
    super.dispose();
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

  void _noteInteraction() {
    if (!mounted) return;
    if (ControlSettings.instance.visibility != ControlsVisibility.autoHide) {
      return;
    }
    if (!_overlaysVisible) return;
    _scheduleAutoHide();
  }

  void _scheduleAutoHide() {
    _autoHideTimer?.cancel();
    if (!mounted || !_overlaysVisible) return;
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

  void _handleSurfaceTap() {
    if (ControlSettings.instance.visibility == ControlsVisibility.show) {
      return;
    }
    setState(() => _overlaysVisible = !_overlaysVisible);
    _scheduleAutoHide();
  }

  void _goToPage(int delta) {
    final next = _page + delta;
    if (next < _firstPage || next > _lastPage) return;
    setState(() {
      _page = next;
      _selected = 0;
    });
  }

  void _moveSelection(int delta) {
    final count = _pageGames.length;
    if (count == 0) return;
    final next = (_selected + delta).clamp(0, count - 1);
    if (next == _selected) return;
    setState(() => _selected = next);
  }

  void _openSelected() {
    final pageGames = _pageGames;
    if (pageGames.isEmpty) return;
    _openGame(pageGames[_selected.clamp(0, pageGames.length - 1)]);
  }

  void _openGame(Game game) {
    _autoHideTimer?.cancel();
    Navigator.of(context)
        .push(
          MaterialPageRoute<void>(
            builder: (context) => EmulatorScreen(game: game),
          ),
        )
        .then((_) {
          if (!mounted) return;
          _focusNode.requestFocus();
          _scheduleAutoHide();
        });
  }

  void _openSettings() {
    _autoHideTimer?.cancel();
    Navigator.of(context)
        .push(
          MaterialPageRoute<void>(
            builder: (context) => const ControlSettingsScreen(),
          ),
        )
        .then((_) {
          if (!mounted) return;
          _focusNode.requestFocus();
          _scheduleAutoHide();
        });
  }

  void _onButton(int button, bool pressed) {
    _noteInteraction();
    if (!pressed) return;
    switch (button) {
      case Controller.buttonUp:
        _moveSelection(-1);
      case Controller.buttonDown:
        _moveSelection(1);
      case Controller.buttonLeft:
        _goToPage(-1);
      case Controller.buttonRight:
        _goToPage(1);
      case Controller.buttonA:
      case Controller.buttonStart:
        _openSelected();
      case Controller.buttonB:
      case Controller.buttonSelect:
        Navigator.of(context).maybePop();
    }
  }

  KeyEventResult _handleKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    _noteInteraction();
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.arrowUp || key == LogicalKeyboardKey.keyW) {
      _moveSelection(-1);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowDown || key == LogicalKeyboardKey.keyS) {
      _moveSelection(1);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowLeft || key == LogicalKeyboardKey.keyA) {
      _goToPage(-1);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowRight ||
        key == LogicalKeyboardKey.keyD) {
      _goToPage(1);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.space ||
        key == LogicalKeyboardKey.keyK) {
      _openSelected();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.escape ||
        key == LogicalKeyboardKey.keyJ ||
        key == LogicalKeyboardKey.shiftLeft ||
        key == LogicalKeyboardKey.shiftRight) {
      Navigator.of(context).maybePop();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final pageGames = _pageGames;
    final background = selectionBackgroundFor(_page);

    return Scaffold(
      backgroundColor: Colors.black,
      body: Focus(
        focusNode: _focusNode,
        autofocus: true,
        onKeyEvent: _handleKey,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final canvas = constraints.biggest;
            final frame = videoFrameFor(canvas);
            return Stack(
              fit: StackFit.expand,
              children: [
                VideoBezel(frame: frame),
                Positioned.fromRect(
                  rect: frame.video,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(frame.portrait ? 8 : 0),
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 300),
                      child: Image.asset(
                        background,
                        key: ValueKey(background),
                        fit: BoxFit.fill,
                        alignment: Alignment.center,
                        errorBuilder: (context, error, stackTrace) =>
                            const SizedBox.shrink(),
                      ),
                    ),
                  ),
                ),
                SafeArea(
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Positioned.fill(
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: _handleSurfaceTap,
                        ),
                      ),
                      Positioned.fromRect(
                        rect: frame.video,
                        child: FittedBox(
                          fit: BoxFit.fill,
                          child: SizedBox(
                            width: kVideoWidth,
                            height: kVideoHeight,
                            child: _buildMenu(
                              const Size(kVideoWidth, kVideoHeight),
                              pageGames,
                            ),
                          ),
                        ),
                      ),
                      _buildTopButtons(),
                      _buildControlsLayer(canvas),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  /// Reproduces the original VCD-300 menu: bright cover art with black
  /// text, a numbered `1.Title` list in a single column near the left,
  /// `GAME MENU` above it and `PAGE n` below it.
  Widget _buildMenu(Size canvas, List<Game> pageGames) {
    final left = (canvas.width * 0.1)
        .clamp(48.0, canvas.width * 0.34)
        .toDouble();
    final listFont = (canvas.height * 0.044).clamp(12.0, 34.0).toDouble();
    final rowStep = listFont * 1.14;
    final listTop = (canvas.height * 0.25)
        .clamp(40.0, canvas.height * 0.30)
        .toDouble();
    final titleFont = math.min(
      (canvas.height * 0.064).clamp(18.0, 48.0).toDouble(),
      math.max(16.0, canvas.width * 0.065),
    );
    final pageFont = math.min(
      (canvas.height * 0.052).clamp(18.0, 48.0).toDouble(),
      math.max(13.0, canvas.width * 0.08),
    );
    final markerWidth = listFont * 0.9;
    final markerGap = listFont * 0.18;
    final rowPad = (listFont * 0.12).clamp(2.0, 5.0).toDouble();
    final markerLeft = left - rowPad - markerWidth - markerGap;
    final listWidth = (canvas.width - left - 12)
        .clamp(120.0, canvas.width * 0.72)
        .toDouble();
    final titleTop = (listTop - titleFont * 1.5).clamp(6.0, listTop).toDouble();
    final pageTop = listTop + rowStep * pageGames.length + rowStep * 1.25;

    return Stack(
      fit: StackFit.expand,
      children: [
        Positioned(
          left: left,
          top: titleTop,
          child: Text(
            'GAME MENU',
            style: _menuStyle(
              titleFont,
              weight: FontWeight.w800,
              letterSpacing: titleFont * 0.1,
            ),
          ),
        ),
        Positioned(
          left: markerLeft,
          top: listTop,
          width: markerWidth + markerGap + listWidth + rowPad * 2,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < pageGames.length; i++)
                SizedBox(
                  height: rowStep,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => _openGame(pageGames[i]),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Padding(
                        padding: EdgeInsets.symmetric(horizontal: rowPad),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SizedBox(
                              width: markerWidth,
                              child: Align(
                                alignment: Alignment.centerRight,
                                child: Text(
                                  i == _selected ? '> ' : '',
                                  style: _menuStyle(listFont),
                                ),
                              ),
                            ),
                            SizedBox(width: markerGap),
                            Flexible(
                              child: Text(
                                (i < 9)
                                    ? '  ${pageGames[i].number}. ${pageGames[i].title}'
                                    : '${pageGames[i].number}. ${pageGames[i].title}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: Colors.black.withAlpha(
                                    i != _selected ? 210 : 255,
                                  ),
                                  fontSize: listFont,
                                  height: 1,
                                  fontWeight: FontWeight.w900,
                                  fontFamily: "serif",
                                  letterSpacing: 1,
                                  shadows: [
                                    Shadow(
                                      color: Colors.white.withAlpha(150),
                                      blurRadius: listFont * 0.14,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        Positioned(
          left: left,
          top: pageTop,
          child: Text(
            'PAGE $_page',
            style: _menuStyle(pageFont, weight: FontWeight.w700),
          ),
        ),
      ],
    );
  }

  TextStyle _menuStyle(
    double fontSize, {
    FontWeight weight = FontWeight.w900,
    bool muted = false,
    double letterSpacing = 0,
  }) {
    return TextStyle(
      color: Colors.black.withAlpha(muted ? 210 : 255),
      fontSize: fontSize,
      height: 1,
      fontWeight: weight,
      letterSpacing: letterSpacing,
      shadows: [
        Shadow(color: Colors.white.withAlpha(150), blurRadius: fontSize * 0.14),
      ],
    );
  }

  Widget _buildTopButtons() {
    final canPop = Navigator.of(context).canPop();
    return Positioned(
      top: 4,
      right: 4,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (canPop) ...[
            _circleButton(
              icon: Icons.arrow_back,
              tooltip: 'Back',
              onTap: () => Navigator.of(context).maybePop(),
            ),
            const SizedBox(width: 6),
          ],
          _circleButton(
            icon: Icons.feedback_outlined,
            tooltip: 'Feedback',
            onTap: () => showFeedbackDialog(context),
          ),
          const SizedBox(width: 6),
          _circleButton(
            icon: Icons.settings_outlined,
            tooltip: 'Settings',
            onTap: _openSettings,
          ),
        ],
      ),
    );
  }

  Widget _circleButton({
    required IconData icon,
    required String tooltip,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.white.withAlpha(180),
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: Tooltip(
        message: tooltip,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(9),
            child: Icon(icon, color: Colors.black, size: 22),
          ),
        ),
      ),
    );
  }

  Widget _buildControlsLayer(Size canvas) {
    return Positioned.fill(
      child: IgnorePointer(
        ignoring: !_overlaysVisible,
        child: AnimatedOpacity(
          opacity: _overlaysVisible ? 1 : 0,
          duration: const Duration(milliseconds: 180),
          child: Stack(children: _buildControls(canvas)),
        ),
      ),
    );
  }

  List<Widget> _buildControls(Size canvas) {
    final settings = ControlSettings.instance;
    final directionPad = settings.dpadStyle == DpadStyle.analog
        ? AnalogStick(onChanged: _onButton)
        : DPad(onChanged: _onButton);
    final actionWidth = math.max(118.0, 44.0 * 2 + settings.actionGap);
    final selectStartWidth = math.max(
      174.0,
      74.0 * 2 + settings.selectStartGap,
    );
    return [
      _place(
        canvas: canvas,
        center: settings.navCenter,
        baseBox: const Size(152, 152),
        scale: settings.navScale,
        child: directionPad,
      ),
      _place(
        canvas: canvas,
        center: settings.actionCenter,
        baseBox: Size(actionWidth, 60),
        scale: settings.actionScale,
        child: _abPad(),
      ),
      _place(
        canvas: canvas,
        center: settings.selectStartCenter,
        baseBox: Size(selectStartWidth, 48),
        scale: settings.selectStartScale,
        child: _selectStartPad(),
      ),
    ];
  }

  Widget _abPad() {
    final gap = ControlSettings.instance.actionGap;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        PadButton(
          label: 'B',
          onChanged: (pressed) => _onButton(Controller.buttonB, pressed),
        ),
        SizedBox(width: gap),
        PadButton(
          label: 'A',
          onChanged: (pressed) => _onButton(Controller.buttonA, pressed),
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
          label: 'SELECT',
          width: 74,
          height: 32,
          onChanged: (pressed) => _onButton(Controller.buttonSelect, pressed),
        ),
        SizedBox(width: gap),
        PadButton(
          label: 'START',
          width: 74,
          height: 32,
          onChanged: (pressed) => _onButton(Controller.buttonStart, pressed),
        ),
      ],
    );
  }

  Widget _place({
    required Size canvas,
    required Offset center,
    required Size baseBox,
    required double scale,
    required Widget child,
  }) {
    final box = Size(baseBox.width * scale, baseBox.height * scale);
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

    return Positioned(
      left: cx - halfW,
      top: cy - halfH,
      width: box.width,
      height: box.height,
      child: Center(
        child: Transform.scale(scale: scale, child: child),
      ),
    );
  }
}
