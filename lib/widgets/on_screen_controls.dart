import 'package:flutter/material.dart';

import '../nes/controller.dart';

/// Classic cross-shaped direction pad.
class DPad extends StatefulWidget {
  const DPad({super.key, required this.onChanged});

  final void Function(int button, bool pressed) onChanged;

  @override
  State<DPad> createState() => _DPadState();
}

class _DPadState extends State<DPad> {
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
            PadButton(
              icon: Icons.keyboard_arrow_up,
              active: (_active & Controller.buttonUp) != 0,
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                PadButton(
                  icon: Icons.keyboard_arrow_left,
                  active: (_active & Controller.buttonLeft) != 0,
                ),
                const SizedBox(width: 44),
                PadButton(
                  icon: Icons.keyboard_arrow_right,
                  active: (_active & Controller.buttonRight) != 0,
                ),
              ],
            ),
            PadButton(
              icon: Icons.keyboard_arrow_down,
              active: (_active & Controller.buttonDown) != 0,
            ),
          ],
        ),
      ),
    );
  }
}

/// Round analog-style direction stick.
class AnalogStick extends StatefulWidget {
  const AnalogStick({super.key, required this.onChanged});

  final void Function(int button, bool pressed) onChanged;

  @override
  State<AnalogStick> createState() => _AnalogStickState();
}

class _AnalogStickState extends State<AnalogStick> {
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

/// Square face button used by the on-screen gamepad.
class PadButton extends StatelessWidget {
  const PadButton({
    super.key,
    this.icon,
    this.label,
    this.width = 44,
    this.height = 44,
    this.active = false,
    this.idleColor,
    this.fontSize = 13,
    this.activeColor,
    this.foregroundColor,
    this.activeForegroundColor,
    this.onChanged,
  });

  final IconData? icon;
  final String? label;
  final double width;
  final double fontSize;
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
                fontSize: fontSize,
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
