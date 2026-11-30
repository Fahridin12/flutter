package kz.almau.reading_tracker

import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.os.BatteryManager
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * Неделя 11: собственный Platform Channel (MethodChannel).
 *
 * Dart-сторона: lib/data/services/device_channel.dart — канал с тем же именем [CHANNEL].
 * Методы:
 *  - getDeviceInfo  -> Map: manufacturer, model, androidVersion, sdkInt, appVersion
 *  - getBatteryLevel -> Int (0..100)
 *  - shareText(text, subject) -> Boolean, открывает системное окно «Поделиться»
 */
class MainActivity : FlutterActivity() {

    companion object {
        const val CHANNEL = "kz.almau.reading_tracker/device"
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result -> handle(call, result) }
    }

    private fun handle(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "getDeviceInfo" -> result.success(deviceInfo())
            "getBatteryLevel" -> {
                val level = batteryLevel()
                if (level >= 0) result.success(level)
                else result.error("UNAVAILABLE", "Battery level not available", null)
            }
            "shareText" -> {
                val text = call.argument<String>("text")
                if (text.isNullOrBlank()) {
                    result.error("BAD_ARGS", "Argument 'text' is required", null)
                    return
                }
                result.success(shareText(text, call.argument<String>("subject")))
            }
            else -> result.notImplemented()
        }
    }

    private fun deviceInfo(): Map<String, Any> {
        val packageInfo = packageManager.getPackageInfo(packageName, 0)
        return mapOf(
            "manufacturer" to Build.MANUFACTURER,
            "model" to Build.MODEL,
            "androidVersion" to Build.VERSION.RELEASE,
            "sdkInt" to Build.VERSION.SDK_INT,
            "appVersion" to (packageInfo.versionName ?: ""),
        )
    }

    private fun batteryLevel(): Int {
        val manager = getSystemService(Context.BATTERY_SERVICE) as BatteryManager
        val level = manager.getIntProperty(BatteryManager.BATTERY_PROPERTY_CAPACITY)
        if (level in 0..100) return level
        // Запасной путь для устройств, где свойство не поддерживается.
        val intent = registerReceiver(null, IntentFilter(Intent.ACTION_BATTERY_CHANGED)) ?: return -1
        val raw = intent.getIntExtra(BatteryManager.EXTRA_LEVEL, -1)
        val scale = intent.getIntExtra(BatteryManager.EXTRA_SCALE, -1)
        return if (raw >= 0 && scale > 0) raw * 100 / scale else -1
    }

    private fun shareText(text: String, subject: String?): Boolean {
        val send = Intent(Intent.ACTION_SEND).apply {
            type = "text/plain"
            putExtra(Intent.EXTRA_TEXT, text)
            if (!subject.isNullOrBlank()) putExtra(Intent.EXTRA_SUBJECT, subject)
        }
        return try {
            startActivity(Intent.createChooser(send, null))
            true
        } catch (e: Exception) {
            false
        }
    }
}
