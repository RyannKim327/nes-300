package ph.mpop.game300

import android.content.pm.ActivityInfo
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
  override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
    super.configureFlutterEngine(flutterEngine)
    MethodChannel(
      flutterEngine.dartExecutor.binaryMessenger,
      CHANNEL,
    ).setMethodCallHandler { call, result ->
      when (call.method) {
        "setOrientation" -> {
          requestedOrientation = when (call.argument<String>("mode")) {
            "auto" -> ActivityInfo.SCREEN_ORIENTATION_FULL_SENSOR
            "landscape" -> ActivityInfo.SCREEN_ORIENTATION_SENSOR_LANDSCAPE
            "portrait" -> ActivityInfo.SCREEN_ORIENTATION_SENSOR_PORTRAIT
            else -> ActivityInfo.SCREEN_ORIENTATION_UNSPECIFIED
          }
          result.success(null)
        }
        else -> result.notImplemented()
      }
    }
  }

  companion object {
    private const val CHANNEL = "ph.mpop.game300/orientation"
  }
}
