import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'screen_orientation.dart';

enum DpadStyle { cross, analog }

enum ControlsVisibility { show, autoHide, hidden }

class _ControlLayout {
  const _ControlLayout({
    required this.navCenter,
    required this.actionCenter,
    required this.selectStartCenter,
    required this.turboCenter,
    required this.navScale,
    required this.actionScale,
    required this.selectStartScale,
    required this.turboScale,
    required this.actionGap,
    required this.selectStartGap,
    required this.turboGap,
  });

  final Offset navCenter;
  final Offset actionCenter;
  final Offset selectStartCenter;
  final Offset turboCenter;
  final double navScale;
  final double actionScale;
  final double selectStartScale;
  final double turboScale;
  final double actionGap;
  final double selectStartGap;
  final double turboGap;

  _ControlLayout copyWith({
    Offset? navCenter,
    Offset? actionCenter,
    Offset? selectStartCenter,
    Offset? turboCenter,
    double? navScale,
    double? actionScale,
    double? selectStartScale,
    double? turboScale,
    double? actionGap,
    double? selectStartGap,
    double? turboGap,
  }) {
    return _ControlLayout(
      navCenter: navCenter ?? this.navCenter,
      actionCenter: actionCenter ?? this.actionCenter,
      selectStartCenter: selectStartCenter ?? this.selectStartCenter,
      turboCenter: turboCenter ?? this.turboCenter,
      navScale: navScale ?? this.navScale,
      actionScale: actionScale ?? this.actionScale,
      selectStartScale: selectStartScale ?? this.selectStartScale,
      turboScale: turboScale ?? this.turboScale,
      actionGap: actionGap ?? this.actionGap,
      selectStartGap: selectStartGap ?? this.selectStartGap,
      turboGap: turboGap ?? this.turboGap,
    );
  }
}

class ControlSettings extends ChangeNotifier {
  ControlSettings._();

  static final ControlSettings instance = ControlSettings._();

  static const String _kShowTurbo = 'controls.showTurbo';
  static const String _kLegacyShowTurboA = 'controls.showTurboA';
  static const String _kLegacyShowTurboB = 'controls.showTurboB';
  static const String _kDpadStyle = 'controls.dpadStyle';
  static const String _kVisibility = 'controls.visibility';
  static const String _kScreenOrientation = 'display.screenOrientation';
  static const String _kLeftX = 'controls.leftX';
  static const String _kLeftY = 'controls.leftY';
  static const String _kRightX = 'controls.rightX';
  static const String _kRightY = 'controls.rightY';
  static const String _kSelectStartX = 'controls.selectStartX';
  static const String _kSelectStartY = 'controls.selectStartY';
  static const String _kTurboX = 'controls.turboX';
  static const String _kTurboY = 'controls.turboY';
  static const String _kNavScale = 'controls.navScale';
  static const String _kActionScale = 'controls.actionScale';
  static const String _kSelectStartScale = 'controls.selectStartScale';
  static const String _kTurboScale = 'controls.turboScale';
  static const String _kActionGap = 'controls.actionGap';
  static const String _kSelectStartGap = 'controls.selectStartGap';
  static const String _kTurboGap = 'controls.turboGap';

  static const Offset _defaultNav = Offset(0.15, 0.83);
  static const Offset _defaultAction = Offset(0.85, 0.9);
  static const Offset _defaultSelectStart = Offset(0.5, 0.9);
  static const Offset _defaultTurbo = Offset(0.85, 0.8);

  static const double minControlScale = 0.6;
  static const double maxControlScale = 2.0;
  static const double defaultControlScale = 1.0;

  static const double minButtonGap = 0;
  static const double maxButtonGap = 48;
  static const double defaultButtonGap = 14;

  static const _ControlLayout _defaultLayout = _ControlLayout(
    navCenter: _defaultNav,
    actionCenter: _defaultAction,
    selectStartCenter: _defaultSelectStart,
    turboCenter: _defaultTurbo,
    navScale: defaultControlScale,
    actionScale: defaultControlScale,
    selectStartScale: defaultControlScale,
    turboScale: defaultControlScale,
    actionGap: defaultButtonGap,
    selectStartGap: defaultButtonGap,
    turboGap: defaultButtonGap,
  );

  SharedPreferences? _prefs;
  bool _showTurbo = false;
  DpadStyle _dpadStyle = DpadStyle.cross;
  ControlsVisibility _visibility = ControlsVisibility.show;
  ScreenOrientation _screenOrientation = ScreenOrientation.auto;
  Orientation _layoutOrientation = Orientation.landscape;
  _ControlLayout _portraitLayout = _defaultLayout;
  _ControlLayout _landscapeLayout = _defaultLayout;

  bool get showTurbo => _showTurbo;
  DpadStyle get dpadStyle => _dpadStyle;
  ControlsVisibility get visibility => _visibility;
  ScreenOrientation get screenOrientation => _screenOrientation;
  Orientation get layoutOrientation => _layoutOrientation;
  bool get isPortraitLayout => _layoutOrientation == Orientation.portrait;

  _ControlLayout get _layout =>
      isPortraitLayout ? _portraitLayout : _landscapeLayout;

  Offset get navCenter => _layout.navCenter;
  Offset get actionCenter => _layout.actionCenter;
  Offset get selectStartCenter => _layout.selectStartCenter;
  Offset get turboCenter => _layout.turboCenter;
  double get navScale => _layout.navScale;
  double get actionScale => _layout.actionScale;
  double get selectStartScale => _layout.selectStartScale;
  double get turboScale => _layout.turboScale;
  double get actionGap => _layout.actionGap;
  double get selectStartGap => _layout.selectStartGap;
  double get turboGap => _layout.turboGap;

  static double clampScale(double value) =>
      value.clamp(minControlScale, maxControlScale).toDouble();

  static double clampGap(double value) =>
      value.clamp(minButtonGap, maxButtonGap).toDouble();

  static String _k(String base, Orientation o) =>
      '$base.${o == Orientation.portrait ? 'portrait' : 'landscape'}';

  static double _readScale(
    SharedPreferences prefs,
    String key,
    double fallback,
  ) => clampScale(prefs.getDouble(key) ?? fallback);

  static double _readGap(
    SharedPreferences prefs,
    String key,
    double fallback,
  ) => clampGap(prefs.getDouble(key) ?? fallback);

  static Offset _readOffset(
    SharedPreferences prefs,
    String xKey,
    String yKey,
    Offset fallback,
  ) {
    return Offset(
      prefs.getDouble(xKey) ?? fallback.dx,
      prefs.getDouble(yKey) ?? fallback.dy,
    );
  }

  _ControlLayout _readLayout(
    SharedPreferences prefs,
    Orientation o, {
    _ControlLayout? fallback,
  }) {
    final base = fallback ?? _defaultLayout;
    return _ControlLayout(
      navCenter: _readOffset(
        prefs,
        _k(_kLeftX, o),
        _k(_kLeftY, o),
        base.navCenter,
      ),
      actionCenter: _readOffset(
        prefs,
        _k(_kRightX, o),
        _k(_kRightY, o),
        base.actionCenter,
      ),
      selectStartCenter: _readOffset(
        prefs,
        _k(_kSelectStartX, o),
        _k(_kSelectStartY, o),
        base.selectStartCenter,
      ),
      turboCenter: _readOffset(
        prefs,
        _k(_kTurboX, o),
        _k(_kTurboY, o),
        base.turboCenter,
      ),
      navScale: _readScale(prefs, _k(_kNavScale, o), base.navScale),
      actionScale: _readScale(prefs, _k(_kActionScale, o), base.actionScale),
      selectStartScale: _readScale(
        prefs,
        _k(_kSelectStartScale, o),
        base.selectStartScale,
      ),
      turboScale: _readScale(prefs, _k(_kTurboScale, o), base.turboScale),
      actionGap: _readGap(prefs, _k(_kActionGap, o), base.actionGap),
      selectStartGap: _readGap(
        prefs,
        _k(_kSelectStartGap, o),
        base.selectStartGap,
      ),
      turboGap: _readGap(prefs, _k(_kTurboGap, o), base.turboGap),
    );
  }

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    _prefs = prefs;
    _showTurbo =
        prefs.getBool(_kShowTurbo) ??
        ((prefs.getBool(_kLegacyShowTurboA) ?? false) ||
            (prefs.getBool(_kLegacyShowTurboB) ?? false));
    _dpadStyle = prefs.getString(_kDpadStyle) == 'analog'
        ? DpadStyle.analog
        : DpadStyle.cross;
    _visibility = switch (prefs.getString(_kVisibility)) {
      'autoHide' => ControlsVisibility.autoHide,
      'hidden' => ControlsVisibility.hidden,
      _ => ControlsVisibility.show,
    };
    _screenOrientation = switch (prefs.getString(_kScreenOrientation)) {
      'landscape' => ScreenOrientation.landscape,
      'portrait' => ScreenOrientation.portrait,
      _ => ScreenOrientation.auto,
    };

    // Migrate legacy (non-orientation) layout into landscape, then seed portrait
    // from landscape when portrait has no saved layout yet.
    final hasLegacy =
        prefs.containsKey(_kLeftX) || prefs.containsKey(_kNavScale);
    final legacy = hasLegacy
        ? _ControlLayout(
            navCenter: _readOffset(prefs, _kLeftX, _kLeftY, _defaultNav),
            actionCenter: _readOffset(
              prefs,
              _kRightX,
              _kRightY,
              _defaultAction,
            ),
            selectStartCenter: _readOffset(
              prefs,
              _kSelectStartX,
              _kSelectStartY,
              _defaultSelectStart,
            ),
            turboCenter: _readOffset(prefs, _kTurboX, _kTurboY, _defaultTurbo),
            navScale: _readScale(prefs, _kNavScale, defaultControlScale),
            actionScale: _readScale(prefs, _kActionScale, defaultControlScale),
            selectStartScale: _readScale(
              prefs,
              _kSelectStartScale,
              defaultControlScale,
            ),
            turboScale: _readScale(prefs, _kTurboScale, defaultControlScale),
            actionGap: _readGap(prefs, _kActionGap, defaultButtonGap),
            selectStartGap: _readGap(prefs, _kSelectStartGap, defaultButtonGap),
            turboGap: _readGap(prefs, _kTurboGap, defaultButtonGap),
          )
        : null;

    _landscapeLayout = _readLayout(
      prefs,
      Orientation.landscape,
      fallback: legacy ?? _defaultLayout,
    );
    final hasPortrait =
        prefs.containsKey(_k(_kLeftX, Orientation.portrait)) ||
        prefs.containsKey(_k(_kNavScale, Orientation.portrait));
    _portraitLayout = hasPortrait
        ? _readLayout(prefs, Orientation.portrait, fallback: _landscapeLayout)
        : (legacy ?? _landscapeLayout);

    notifyListeners();
  }

  Future<void> setShowTurbo(bool value) async {
    if (_showTurbo == value) return;
    _showTurbo = value;
    notifyListeners();
    await _prefs?.setBool(_kShowTurbo, value);
  }

  Future<void> setVisibility(ControlsVisibility value) async {
    if (_visibility == value) return;
    _visibility = value;
    notifyListeners();
    await _prefs?.setString(_kVisibility, switch (value) {
      ControlsVisibility.autoHide => 'autoHide',
      ControlsVisibility.hidden => 'hidden',
      ControlsVisibility.show => 'show',
    });
  }

  Future<void> setScreenOrientation(ScreenOrientation value) async {
    if (_screenOrientation == value) return;
    _screenOrientation = value;
    notifyListeners();
    await _prefs?.setString(_kScreenOrientation, value.name);
    await ScreenOrientationController.apply(value);
  }

  Future<void> setDpadStyle(DpadStyle value) async {
    if (_dpadStyle == value) return;
    _dpadStyle = value;
    notifyListeners();
    await _prefs?.setString(
      _kDpadStyle,
      value == DpadStyle.analog ? 'analog' : 'cross',
    );
  }

  void updateLayoutOrientation(Orientation value) {
    if (_layoutOrientation == value) return;
    _layoutOrientation = value;
    // Defer notification to avoid setState/markNeedsBuild during build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_layoutOrientation == value) notifyListeners();
    });
  }

  void _updateLayout(_ControlLayout Function(_ControlLayout) mutate) {
    final next = mutate(_layout);
    if (isPortraitLayout) {
      _portraitLayout = next;
    } else {
      _landscapeLayout = next;
    }
    notifyListeners();
  }

  void setNavCenter(Offset value) =>
      _updateLayout((l) => l.copyWith(navCenter: value));
  void setActionCenter(Offset value) =>
      _updateLayout((l) => l.copyWith(actionCenter: value));
  void setSelectStartCenter(Offset value) =>
      _updateLayout((l) => l.copyWith(selectStartCenter: value));
  void setTurboCenter(Offset value) =>
      _updateLayout((l) => l.copyWith(turboCenter: value));

  void setNavScale(double value) {
    final next = clampScale(value);
    if (_layout.navScale == next) return;
    _updateLayout((l) => l.copyWith(navScale: next));
  }

  void setActionScale(double value) {
    final next = clampScale(value);
    if (_layout.actionScale == next) return;
    _updateLayout((l) => l.copyWith(actionScale: next));
  }

  void setSelectStartScale(double value) {
    final next = clampScale(value);
    if (_layout.selectStartScale == next) return;
    _updateLayout((l) => l.copyWith(selectStartScale: next));
  }

  void setTurboScale(double value) {
    final next = clampScale(value);
    if (_layout.turboScale == next) return;
    _updateLayout((l) => l.copyWith(turboScale: next));
  }

  void setActionGap(double value) {
    final next = clampGap(value);
    if (_layout.actionGap == next) return;
    _updateLayout((l) => l.copyWith(actionGap: next));
  }

  void setSelectStartGap(double value) {
    final next = clampGap(value);
    if (_layout.selectStartGap == next) return;
    _updateLayout((l) => l.copyWith(selectStartGap: next));
  }

  void setTurboGap(double value) {
    final next = clampGap(value);
    if (_layout.turboGap == next) return;
    _updateLayout((l) => l.copyWith(turboGap: next));
  }

  Future<void> savePositions() async {
    final prefs = _prefs;
    if (prefs == null) return;
    final o = _layoutOrientation;
    final l = _layout;
    await prefs.setDouble(_k(_kLeftX, o), l.navCenter.dx);
    await prefs.setDouble(_k(_kLeftY, o), l.navCenter.dy);
    await prefs.setDouble(_k(_kRightX, o), l.actionCenter.dx);
    await prefs.setDouble(_k(_kRightY, o), l.actionCenter.dy);
    await prefs.setDouble(_k(_kSelectStartX, o), l.selectStartCenter.dx);
    await prefs.setDouble(_k(_kSelectStartY, o), l.selectStartCenter.dy);
    await prefs.setDouble(_k(_kTurboX, o), l.turboCenter.dx);
    await prefs.setDouble(_k(_kTurboY, o), l.turboCenter.dy);
    await prefs.setDouble(_k(_kNavScale, o), l.navScale);
    await prefs.setDouble(_k(_kActionScale, o), l.actionScale);
    await prefs.setDouble(_k(_kSelectStartScale, o), l.selectStartScale);
    await prefs.setDouble(_k(_kTurboScale, o), l.turboScale);
    await prefs.setDouble(_k(_kActionGap, o), l.actionGap);
    await prefs.setDouble(_k(_kSelectStartGap, o), l.selectStartGap);
    await prefs.setDouble(_k(_kTurboGap, o), l.turboGap);
  }

  Future<void> resetPositions() async {
    _updateLayout((_) => _defaultLayout);
    await savePositions();
  }
}
