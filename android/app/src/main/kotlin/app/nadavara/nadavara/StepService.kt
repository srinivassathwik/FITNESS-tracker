package app.nadavara.nadavara

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper

/**
 * Keeps the phone's built-in step counter readings saved while tracking is on.
 * The counter itself runs in hardware; this service only records
 * (time, counter) snapshots. The app turns them into daily totals.
 */
class StepService : Service(), SensorEventListener {
    private lateinit var sm: SensorManager
    private var sensor: Sensor? = null
    private var latest: Long = -1
    private var lastWrite = 0L
    private val handler = Handler(Looper.getMainLooper())

    private val tick = object : Runnable {
        override fun run() {
            try { sm.flush(this@StepService) } catch (_: Exception) {}
            writeSnapshot(force = true)
            handler.postDelayed(this, 5 * 60 * 1000L)
        }
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == ACTION_STOP) {
            Store.setTrackingOn(this, false)
            stopSelfSafely()
            return START_NOT_STICKY
        }
        sm = getSystemService(Context.SENSOR_SERVICE) as SensorManager
        try {
            startInForeground()
        } catch (_: Exception) {
            // Android refused (for example the activity permission was taken back, or a
            // background start was blocked). Turn the switch off so the app shows the
            // truth and asks again, instead of crashing.
            Store.setTrackingOn(this, false)
            stopSelf()
            return START_NOT_STICKY
        }
        Store.setTrackingOn(this, true)
        sensor = sm.getDefaultSensor(Sensor.TYPE_STEP_COUNTER)
        if (sensor == null) {
            // This phone has no step counter: nothing to do.
            Store.setTrackingOn(this, false)
            stopSelfSafely()
            return START_NOT_STICKY
        }
        sm.unregisterListener(this)
        // Let the hardware batch readings for up to one minute to save power.
        sm.registerListener(this, sensor, SensorManager.SENSOR_DELAY_NORMAL, 60_000_000)
        handler.removeCallbacks(tick)
        handler.postDelayed(tick, 5 * 60 * 1000L)
        return START_STICKY
    }

    private fun startInForeground() {
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= 26) {
            val ch = NotificationChannel(CHANNEL, "Step counting", NotificationManager.IMPORTANCE_LOW)
            ch.description = "Shown while NadavaRa is counting your steps"
            ch.setShowBadge(false)
            nm.createNotificationChannel(ch)
        }
        val open = PendingIntent.getActivity(
            this, 0, Intent(this, MainActivity::class.java),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
        val stop = PendingIntent.getService(
            this, 1, Intent(this, StepService::class.java).setAction(ACTION_STOP),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
        val b = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(this, CHANNEL) else Notification.Builder(this)
        val n = b.setContentTitle("NadavaRa is counting your steps")
            .setContentText("Tap to open. Use Turn off to stop counting.")
            .setSmallIcon(R.drawable.ic_stat_walk)
            .setContentIntent(open)
            .addAction(Notification.Action.Builder(null, "Turn off", stop).build())
            .setOngoing(true)
            .build()
        if (Build.VERSION.SDK_INT >= 29) {
            val type = if (Build.VERSION.SDK_INT >= 34) ServiceInfo.FOREGROUND_SERVICE_TYPE_HEALTH else 0
            startForeground(NOTIF_ID, n, type)
        } else {
            startForeground(NOTIF_ID, n)
        }
    }

    override fun onSensorChanged(e: SensorEvent) {
        latest = e.values[0].toLong()
        writeSnapshot(force = false)
    }

    override fun onAccuracyChanged(s: Sensor?, a: Int) {}

    private fun writeSnapshot(force: Boolean) {
        if (latest < 0) return
        val now = System.currentTimeMillis()
        if (!force && now - lastWrite < 60_000L) return
        lastWrite = now
        Store.addSnapshot(this, now, latest)
    }

    private fun stopSelfSafely() {
        handler.removeCallbacks(tick)
        try { sm.unregisterListener(this) } catch (_: Exception) {}
        if (Build.VERSION.SDK_INT >= 24) stopForeground(STOP_FOREGROUND_REMOVE) else @Suppress("DEPRECATION") stopForeground(true)
        stopSelf()
    }

    override fun onDestroy() {
        handler.removeCallbacks(tick)
        try { sm.unregisterListener(this) } catch (_: Exception) {}
        writeSnapshot(force = true)
        super.onDestroy()
    }

    companion object {
        const val CHANNEL = "tracking"
        const val NOTIF_ID = 1001
        const val ACTION_STOP = "app.nadavara.STOP"

        fun start(c: Context) {
            val i = Intent(c, StepService::class.java)
            if (Build.VERSION.SDK_INT >= 26) c.startForegroundService(i) else c.startService(i)
        }

        fun stop(c: Context) {
            Store.setTrackingOn(c, false)
            c.stopService(Intent(c, StepService::class.java))
        }
    }
}
