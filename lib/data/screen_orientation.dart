import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Default screen orientation chosen in the settings screen.
enum ScreenOrientation { auto, landscape, portrait }

/// Applies the requested orientation to both Flutter and the native host.
///
/// Flutter's [SystemChrome.setPreferredOrientations] alone follows the device's
/// rotation lock on Android. The platform channel sets the Activity orientation
/// directly with the sensor-based constants so "auto" really rotates even when
/// the device's auto-rotate switch is off.
class ScreenOrientationController {
  const ScreenOrientationController._();

  static const MethodChannel _channel = MethodChannel(
    'ph.mpop.game300/orientation',
  );

  static Future<void> apply(ScreenOrientation mode) async {
    final orientations = switch (mode) {
      ScreenOrientation.auto => DeviceOrientation.values,
      ScreenOrientation.landscape => const [
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ],
      ScreenOrientation.portrait => const [
        DeviceOrientation.portraitUp,
        DeviceOrientation.portraitDown,
      ],
    };

    await SystemChrome.setPreferredOrientations(orientations);

    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await _channel.invokeMethod<void>('setOrientation', {'mode': mode.name});
    } on MissingPluginException {
      // Older/other Android hosts fall back to the Flutter setting above.
    }
  }
}
