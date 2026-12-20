import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'screen_orientation.dart';

enum DpadStyle { cross, analog }

enum ControlsVisibility { show, autoHide, hidden }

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

  static const Offset _defaultNav = Offset(0.16, 0.82);
  static const Offset _defaultAction = Offset(0.82, 0.78);
  static const Offset _defaultSelectStart = Offset(0.5, 0.9);
  static const Offset _defaultTurbo = Offset(0.82, 0.78);

  static const double minControlScale = 0.6;
  static const double maxControlScale = 2.0;
  static const double defaultControlScale = 1.0;

  static const double minButtonGap = 0;
  static const double maxButtonGap = 48;
  static const double defaultButtonGap = 14;

  SharedPreferences? _prefs;
  bool _showTurbo = false;
  DpadStyle _dpadStyle = DpadStyle.cross;
  ControlsVisibility _visibility = ControlsVisibility.show;
  ScreenOrientation _screenOrientation = ScreenOrientation.auto;
  Offset _navCenter = _defaultNav;
  Offset _actionCenter = _defaultAction;
  Offset _selectStartCenter = _defaultSelectStart;
  Offset _turboCenter = _defaultTurbo;
  double _navScale = defaultControlScale;
  double _actionScale = defaultControlScale;
  double _selectStartScale = defaultControlScale;
  double _turboScale = defaultControlScale;
  double _actionGap = defaultButtonGap;
  double _selectStartGap = defaultButtonGap;
  double _turboGap = defaultButtonGap;

  bool get showTurbo => _showTurbo;
  DpadStyle get dpadStyle => _dpadStyle;
  ControlsVisibility get visibility => _visibility;
  ScreenOrientation get screenOrientation => _screenOrientation;
  Offset get navCenter => _navCenter;
  Offset get actionCenter => _actionCenter;
  Offset get selectStartCenter => _selectStartCenter;
  Offset get turboCenter => _turboCenter;
  double get navScale => _navScale;
  double get actionScale => _actionScale;
  double get selectStartScale => _selectStartScale;
  double get turboScale => _turboScale;
  double get actionGap => _actionGap;
  double get selectStartGap => _selectStartGap;
  double get turboGap => _turboGap;

  static double clampScale(double value) =>
      value.clamp(minControlScale, maxControlScale).toDouble();

  static double clampGap(double value) =>
      value.clamp(minButtonGap, maxButtonGap).toDouble();

  static double _readScale(SharedPreferences prefs, String key) =>
      clampScale(prefs.getDouble(key) ?? defaultControlScale);

  static double _readGap(SharedPreferences prefs, String key) =>
      clampGap(prefs.getDouble(key) ?? defaultButtonGap);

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
    _navCenter = Offset(
      prefs.getDouble(_kLeftX) ?? _defaultNav.dx,
      prefs.getDouble(_kLeftY) ?? _defaultNav.dy,
    );
    _actionCenter = Offset(
      prefs.getDouble(_kRightX) ?? _defaultAction.dx,
      prefs.getDouble(_kRightY) ?? _defaultAction.dy,
    );
    _selectStartCenter = Offset(
      prefs.getDouble(_kSelectStartX) ?? _defaultSelectStart.dx,
      prefs.getDouble(_kSelectStartY) ?? _defaultSelectStart.dy,
    );
    _turboCenter = Offset(
      prefs.getDouble(_kTurboX) ?? _defaultTurbo.dx,
      prefs.getDouble(_kTurboY) ?? _defaultTurbo.dy,
    );
    _navScale = _readScale(prefs, _kNavScale);
    _actionScale = _readScale(prefs, _kActionScale);
    _selectStartScale = _readScale(prefs, _kSelectStartScale);
    _turboScale = _readScale(prefs, _kTurboScale);
    _actionGap = _readGap(prefs, _kActionGap);
    _selectStartGap = _readGap(prefs, _kSelectStartGap);
    _turboGap = _readGap(prefs, _kTurboGap);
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

  void setNavCenter(Offset value) {
    _navCenter = value;
    notifyListeners();
  }

  void setActionCenter(Offset value) {
    _actionCenter = value;
    notifyListeners();
  }

  void setSelectStartCenter(Offset value) {
    _selectStartCenter = value;
    notifyListeners();
  }

  void setTurboCenter(Offset value) {
    _turboCenter = value;
    notifyListeners();
  }

  void setNavScale(double value) {
    final next = clampScale(value);
    if (_navScale == next) return;
    _navScale = next;
    notifyListeners();
  }

  void setActionScale(double value) {
    final next = clampScale(value);
    if (_actionScale == next) return;
    _actionScale = next;
    notifyListeners();
  }

  void setSelectStartScale(double value) {
    final next = clampScale(value);
    if (_selectStartScale == next) return;
    _selectStartScale = next;
    notifyListeners();
  }

  void setTurboScale(double value) {
    final next = clampScale(value);
    if (_turboScale == next) return;
    _turboScale = next;
    notifyListeners();
  }

  void setActionGap(double value) {
    final next = clampGap(value);
    if (_actionGap == next) return;
    _actionGap = next;
    notifyListeners();
  }

  void setSelectStartGap(double value) {
    final next = clampGap(value);
    if (_selectStartGap == next) return;
    _selectStartGap = next;
    notifyListeners();
  }

  void setTurboGap(double value) {
    final next = clampGap(value);
    if (_turboGap == next) return;
    _turboGap = next;
    notifyListeners();
  }

  Future<void> savePositions() async {
    final prefs = _prefs;
    if (prefs == null) return;
    await prefs.setDouble(_kLeftX, _navCenter.dx);
    await prefs.setDouble(_kLeftY, _navCenter.dy);
    await prefs.setDouble(_kRightX, _actionCenter.dx);
    await prefs.setDouble(_kRightY, _actionCenter.dy);
    await prefs.setDouble(_kSelectStartX, _selectStartCenter.dx);
    await prefs.setDouble(_kSelectStartY, _selectStartCenter.dy);
    await prefs.setDouble(_kTurboX, _turboCenter.dx);
    await prefs.setDouble(_kTurboY, _turboCenter.dy);
    await prefs.setDouble(_kNavScale, _navScale);
    await prefs.setDouble(_kActionScale, _actionScale);
    await prefs.setDouble(_kSelectStartScale, _selectStartScale);
    await prefs.setDouble(_kTurboScale, _turboScale);
    await prefs.setDouble(_kActionGap, _actionGap);
    await prefs.setDouble(_kSelectStartGap, _selectStartGap);
    await prefs.setDouble(_kTurboGap, _turboGap);
  }

  Future<void> resetPositions() async {
    _navCenter = _defaultNav;
    _actionCenter = _defaultAction;
    _selectStartCenter = _defaultSelectStart;
    _turboCenter = _defaultTurbo;
    _navScale = defaultControlScale;
    _actionScale = defaultControlScale;
    _selectStartScale = defaultControlScale;
    _turboScale = defaultControlScale;
    _actionGap = defaultButtonGap;
    _selectStartGap = defaultButtonGap;
    _turboGap = defaultButtonGap;
    notifyListeners();
    await savePositions();
  }
}
