class Controller {
  static const int buttonA = 0x01;
  static const int buttonB = 0x02;
  static const int buttonSelect = 0x04;
  static const int buttonStart = 0x08;
  static const int buttonUp = 0x10;
  static const int buttonDown = 0x20;
  static const int buttonLeft = 0x40;
  static const int buttonRight = 0x80;

  int buttons = 0;
  int _shift = 0;
  bool _strobe = false;

  void setButton(int button, bool pressed) {
    if (pressed) {
      buttons |= button;
    } else {
      buttons &= ~button;
    }
    if (_strobe) _shift = buttons;
  }

  void setButtons(int value) {
    buttons = value & 0xFF;
    if (_strobe) _shift = buttons;
  }

  void write(int value) {
    _strobe = (value & 1) != 0;
    if (_strobe) _shift = buttons;
  }

  int read() {
    final result = _shift & 1;
    if (!_strobe) {
      _shift = (_shift >> 1) | 0x80;
    }
    return result;
  }

  void reset() {
    buttons = 0;
    _shift = 0;
    _strobe = false;
  }
}
