import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum DpadStyle { cross, analog }

class ControlSettings extends ChangeNotifier {
  ControlSettings._();

  static final ControlSettings instance = ControlSettings._();

  static const String _kShowTurboA = 'controls.showTurboA';
  static const String _kShowTurboB = 'controls.showTurboB';
  static const String _kDpadStyle = 'controls.dpadStyle';
  static const String _kLeftX = 'controls.leftX';
  static const String _kLeftY = 'controls.leftY';
  static const String _kRightX = 'controls.rightX';
  static const String _kRightY = 'controls.rightY';

  static const Offset _defaultLeft = Offset(0.16, 0.82);
  static const Offset _defaultRight = Offset(0.82, 0.78);

  SharedPreferences? _prefs;
  bool _showTurboA = false;
  bool _showTurboB = false;
  DpadStyle _dpadStyle = DpadStyle.cross;
  Offset _leftCenter = _defaultLeft;
  Offset _rightCenter = _defaultRight;

  bool get showTurboA => _showTurboA;
  bool get showTurboB => _showTurboB;
  DpadStyle get dpadStyle => _dpadStyle;
  Offset get leftCenter => _leftCenter;
  Offset get rightCenter => _rightCenter;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    _prefs = prefs;
    _showTurboA = prefs.getBool(_kShowTurboA) ?? false;
    _showTurboB = prefs.getBool(_kShowTurboB) ?? false;
    _dpadStyle = prefs.getString(_kDpadStyle) == 'analog'
        ? DpadStyle.analog
        : DpadStyle.cross;
    _leftCenter = Offset(
      prefs.getDouble(_kLeftX) ?? _defaultLeft.dx,
      prefs.getDouble(_kLeftY) ?? _defaultLeft.dy,
    );
    _rightCenter = Offset(
      prefs.getDouble(_kRightX) ?? _defaultRight.dx,
      prefs.getDouble(_kRightY) ?? _defaultRight.dy,
    );
    notifyListeners();
  }

  Future<void> setShowTurboA(bool value) async {
    if (_showTurboA == value) return;
    _showTurboA = value;
    notifyListeners();
    await _prefs?.setBool(_kShowTurboA, value);
  }

  Future<void> setShowTurboB(bool value) async {
    if (_showTurboB == value) return;
    _showTurboB = value;
    notifyListeners();
    await _prefs?.setBool(_kShowTurboB, value);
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

  void setLeftCenter(Offset value) {
    _leftCenter = value;
    notifyListeners();
  }

  void setRightCenter(Offset value) {
    _rightCenter = value;
    notifyListeners();
  }

  Future<void> savePositions() async {
    final prefs = _prefs;
    if (prefs == null) return;
    await prefs.setDouble(_kLeftX, _leftCenter.dx);
    await prefs.setDouble(_kLeftY, _leftCenter.dy);
    await prefs.setDouble(_kRightX, _rightCenter.dx);
    await prefs.setDouble(_kRightY, _rightCenter.dy);
  }

  Future<void> resetPositions() async {
    _leftCenter = _defaultLeft;
    _rightCenter = _defaultRight;
    notifyListeners();
    await savePositions();
  }
}
