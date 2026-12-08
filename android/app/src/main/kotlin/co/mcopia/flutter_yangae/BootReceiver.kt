package co.mcopia.flutter_yangae

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Handler
import android.os.Looper

class BootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        val action = intent?.action ?: return
        if (action != Intent.ACTION_BOOT_COMPLETED &&
            action != Intent.ACTION_LOCKED_BOOT_COMPLETED &&
            action != "android.intent.action.QUICKBOOT_POWERON" &&
            action != Intent.ACTION_MY_PACKAGE_REPLACED
        ) {
            return
        }

        val prefs = context.getSharedPreferences(
            "FlutterSharedPreferences",
            Context.MODE_PRIVATE,
        )
        val autoStart = prefs.getBoolean("flutter.auto_start_on_boot", true)
        if (!autoStart) return

        val appContext = context.applicationContext
        // Delay slightly so system UI finishes boot before we take over fullscreen.
        Handler(Looper.getMainLooper()).postDelayed({
            val launch = Intent(appContext, MainActivity::class.java).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP)
                addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP)
                addFlags(Intent.FLAG_ACTIVITY_RESET_TASK_IF_NEEDED)
                putExtra("from_boot", true)
            }
            try {
                appContext.startActivity(launch)
            } catch (_: Exception) {
                // Ignore if OEM blocks background start; user can open the app manually.
            }
        }, if (Build.VERSION.SDK_INT >= 31) 2500L else 1200L)
    }
}
