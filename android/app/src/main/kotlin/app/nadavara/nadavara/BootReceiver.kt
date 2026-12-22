package app.nadavara.nadavara

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/** Starts counting again after the phone restarts, only if the switch was on. */
class BootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == Intent.ACTION_BOOT_COMPLETED && Store.isTrackingOn(context)) {
            try { StepService.start(context) } catch (_: Exception) { /* app will restart it when opened */ }
        }
    }
}
