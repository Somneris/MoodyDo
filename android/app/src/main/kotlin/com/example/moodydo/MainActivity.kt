package com.example.moodydo

import android.app.UiModeManager
import android.content.Context
import android.graphics.Color
import android.graphics.drawable.ColorDrawable
import android.os.Build
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/** Abre la app con el tema elegido en ella, aunque el del teléfono sea otro. */
class MainActivity : FlutterActivity() {
    private val prefs get() = getSharedPreferences("moodydo_theme", Context.MODE_PRIVATE)

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        when (prefs.getString("mode", null)) {
            "dark" -> window.setBackgroundDrawable(ColorDrawable(Color.parseColor("#050C18")))
            "light" -> window.setBackgroundDrawable(ColorDrawable(Color.WHITE))
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "moodydo/theme").setMethodCallHandler { call, result ->
            if (call.method != "setNight") {
                result.notImplemented()
                return@setMethodCallHandler
            }
            val mode = call.arguments as? String ?: "system"
            prefs.edit().putString("mode", mode).apply()
            // Desde Android 12 el sistema también pinta así la pantalla de carga.
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                val night = when (mode) {
                    "dark" -> UiModeManager.MODE_NIGHT_YES
                    "light" -> UiModeManager.MODE_NIGHT_NO
                    else -> UiModeManager.MODE_NIGHT_AUTO
                }
                (getSystemService(Context.UI_MODE_SERVICE) as UiModeManager).setApplicationNightMode(night)
            }
            result.success(null)
        }
    }
}
