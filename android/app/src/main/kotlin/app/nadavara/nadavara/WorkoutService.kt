package app.nadavara.nadavara

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder

/**
 * Runs only while a GPS workout is recording. Its job is to tell Android that the
 * app is doing something the person asked for, so location keeps arriving with the
 * screen off. It records nothing itself; the app reads the GPS stream.
 */
class WorkoutService : Service() {
    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        try {
            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            if (Build.VERSION.SDK_INT >= 26) {
                val ch = NotificationChannel(CHANNEL, "Workout recording", NotificationManager.IMPORTANCE_LOW)
                ch.description = "Shown while NadavaRa records a GPS workout"
                ch.setShowBadge(false)
                nm.createNotificationChannel(ch)
            }
            val open = PendingIntent.getActivity(
                this, 2, Intent(this, MainActivity::class.java),
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
            val b = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(this, CHANNEL) else Notification.Builder(this)
            val n = b.setContentTitle("NadavaRa is recording your workout")
                .setContentText("Tap to open and stop it.")
                .setSmallIcon(R.drawable.ic_stat_walk)
                .setContentIntent(open)
                .setOngoing(true)
                .build()
            if (Build.VERSION.SDK_INT >= 29) {
                startForeground(NOTIF_ID, n, ServiceInfo.FOREGROUND_SERVICE_TYPE_LOCATION)
            } else {
                startForeground(NOTIF_ID, n)
            }
        } catch (_: Exception) {
            stopSelf() // Android refused; the workout still records while the screen is on
            return START_NOT_STICKY
        }
        return START_NOT_STICKY
    }

    /** If the app is swiped away the recording is gone, so remove the notification too. */
    override fun onTaskRemoved(rootIntent: Intent?) {
        stopSelf()
        super.onTaskRemoved(rootIntent)
    }

    companion object {
        const val CHANNEL = "workout"
        const val NOTIF_ID = 1002

        fun start(c: Context) {
            try {
                val i = Intent(c, WorkoutService::class.java)
                if (Build.VERSION.SDK_INT >= 26) c.startForegroundService(i) else c.startService(i)
            } catch (_: Exception) { /* keep recording without it */ }
        }

        fun stop(c: Context) {
            try { c.stopService(Intent(c, WorkoutService::class.java)) } catch (_: Exception) {}
        }
    }
}
