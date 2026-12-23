package app.nadavara.nadavara

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/** Starts counting again after the phone restarts or the app is updated, only if the switch was on. */
class BootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val restarted = intent.action == Intent.ACTION_BOOT_COMPLETED ||
            intent.action == Intent.ACTION_MY_PACKAGE_REPLACED
        if (restarted && Store.isTrackingOn(context)) {
            try { StepService.start(context) } catch (_: Exception) { /* app will restart it when opened */ }
        }
    }
}
