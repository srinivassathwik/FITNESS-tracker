package app.nadavara.nadavara

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.content.pm.ServiceInfo
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener2
import android.hardware.SensorManager
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import android.os.SystemClock
import android.provider.Settings

/**
 * Keeps the phone's built-in step counter readings saved while tracking is on.
 * The counter itself runs in hardware; this service only records
 * (time, counter) snapshots. The app turns them into daily totals.
 */
class StepService : Service(), SensorEventListener2 {
    private lateinit var sm: SensorManager
    private var sensor: Sensor? = null
    private var latest: Long = -1
    private var latestAt = 0L   // when that reading really happened
    private var lastSaved = -1L // newest reading already in the store
    private var latestUp = 0L   // the same moment as time since the phone was switched on
    private var lastWrite = 0L
    private var lastWriteUp = -1L
    private val waiters = mutableListOf<() -> Unit>() // screens waiting for an up-to-date number
    private val handler = Handler(Looper.getMainLooper())

    // ---- sleep detection signals and sensor usage (all optional, all on-phone) ----
    private var started = false
    private var watching = false // sleep detection has what it needs right now
    private var lastDark: Boolean? = null
    private var lastAcct = 0L
    private val active = mutableSetOf<String>()
    private var lastLogged = -1L
    private var screenOn = false
    private var motionOn = false
    private var lightOn = false
    private var mBucket = -1L
    private var mTotal = 0
    private var mMoving = 0
    private var lastLightLog = 0L

    private val screenCb = object : BroadcastReceiver() {
        override fun onReceive(c: Context, i: Intent) {
            val on = i.action == Intent.ACTION_SCREEN_ON
            Store.addSignal(this@StepService, "${System.currentTimeMillis()},${if (on) 1 else 0}")
        }
    }

    private val tick = object : Runnable {
        override fun run() {
            // Only ask for the newest number here. It is saved in onFlushCompleted, once it
            // has arrived. Saving right away would store an old number with a new time, and
            // the steps in between would later look too fast to be real and be dropped.
            requestFlush()
            accountUsage()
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
        if (intent?.action == ACTION_REFRESH && started) {
            // A sensor switch changed while counting: only the extras are re-applied.
            try { startInForeground() } catch (_: Exception) {}
            applySensing()
            return START_STICKY
        }
        try {
            startInForeground()
        } catch (_: Exception) {
            // Android refused (for example the activity permission was taken back, or a
            // background start was blocked). Without the permission the switch goes off, so
            // the app shows the truth and asks again. Otherwise it stays on and counting is
            // started again the next time the app opens.
            val allowed = Build.VERSION.SDK_INT < 29 ||
                checkSelfPermission(android.Manifest.permission.ACTIVITY_RECOGNITION) == PackageManager.PERMISSION_GRANTED
            if (!allowed) Store.setTrackingOn(this, false)
            stopSelf()
            return START_NOT_STICKY
        }
        Store.setTrackingOn(this, true)
        discard = false
        sensor = sm.getDefaultSensor(Sensor.TYPE_STEP_COUNTER)
        if (sensor == null) {
            // This phone has no step counter: nothing to do.
            Store.setTrackingOn(this, false)
            stopSelfSafely()
            return START_NOT_STICKY
        }
        sm.unregisterListener(this)
        motionOn = false // unregisterListener(this) above also dropped these two
        lightOn = false
        // Let the hardware batch readings for up to one minute to save power.
        sm.registerListener(this, sensor, SensorManager.SENSOR_DELAY_NORMAL, 60_000_000)
        handler.removeCallbacks(tick)
        handler.postDelayed(tick, 5 * 60 * 1000L)
        beginSensing()
        instance = this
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
        when (e.sensor.type) {
            Sensor.TYPE_ACCELEROMETER -> { onAccel(e); return }
            Sensor.TYPE_LIGHT -> { onLight(e); return }
        }
        val v = e.values[0].toLong()
        // Some phones report 0 for a moment before the real number. Zero steps since the
        // phone started tells us nothing anyway, so it is never used.
        if (v <= 0L) return
        latest = v
        latestAt = realTimeOf(e)
        latestUp = SystemClock.elapsedRealtime() - (System.currentTimeMillis() - latestAt)
        if (latestUp <= lastWriteUp || latestUp < 0L) latestUp = SystemClock.elapsedRealtime()
        // Measured on the phone's own running time, so changing the clock cannot stop it.
        if (lastWriteUp < 0L || latestUp - lastWriteUp >= 60_000L) writeSnapshot(latestAt, latestUp)
    }

    /** Event time, or now when a phone reports a time that cannot be right. */
    private fun realTimeOf(e: SensorEvent): Long {
        val now = System.currentTimeMillis()
        val t = wallOf(e)
        return if (t > now || t <= lastWrite) now else t
    }

    private fun requestFlush(): Boolean =
        try { sm.flush(this) } catch (_: Exception) { false }

    /** Every waiting reading has been delivered, so [latest] is true right now. */
    override fun onFlushCompleted(s: Sensor?) {
        if (s?.type != Sensor.TYPE_STEP_COUNTER) return
        val now = System.currentTimeMillis()
        val up = SystemClock.elapsedRealtime()
        if (latest != lastSaved || up - lastWriteUp >= 4 * 60_000L) writeSnapshot(now, up)
        answerWaiters()
    }

    /** Runs [done] when the newest step number is saved, or after a short wait at most. */
    private fun whenFresh(done: () -> Unit) {
        waiters.add(done)
        if (!requestFlush()) { saveIfNew(); answerWaiters(); return }
        handler.postDelayed({ saveIfNew(); answerWaiters() }, 1200L)
    }

    private fun answerWaiters() {
        val w = waiters.toList()
        waiters.clear()
        for (f in w) f()
    }

    private fun saveIfNew() {
        if (latest >= 0 && latest != lastSaved) writeSnapshot(latestAt, latestUp)
    }

    override fun onAccuracyChanged(s: Sensor?, a: Int) {}

    /** Saves the newest reading with the moment at which it was true, on both clocks. */
    private fun writeSnapshot(now: Long, up: Long) {
        if (latest < 0 || discard) return
        lastWrite = now
        lastWriteUp = up
        lastSaved = latest
        Store.addSnapshot(this, now, latest, bootNumber(this), up)
        if (lastLogged >= 0 && latest > lastLogged && watching) {
            Store.addSignal(this, "$now,P,${latest - lastLogged}")
        }
        lastLogged = latest
        accountUsage()
    }

    // ---- sleep detection and sensor usage ---------------------------------------

    /** Called once per run of the service. */
    private fun beginSensing() {
        if (!started) {
            started = true
            lastAcct = System.currentTimeMillis()
        }
        applySensing()
    }

    /**
     * Marks the time between stopWatching and startWatching as "not watched", so hours
     * with sleep detection (or its screen signal) switched off never look like sleep.
     */
    private fun startWatching() {
        if (watching) return
        watching = true
        val now = System.currentTimeMillis()
        // A start that does not follow a clean stop means the app was killed or the
        // phone restarted: that time is also "not watched".
        val last = Store.lastSignal(this)
        Store.addSignal(this, if (last != null && last.second != "E") "$now,S,1,${last.first}" else "$now,S,0")
    }

    private fun stopWatching() {
        if (!watching) return
        flushMotion()
        watching = false
        Store.addSignal(this, "${System.currentTimeMillis()},E")
    }

    /** Starts or stops the screen, motion and light logging to match the switches. */
    private fun applySensing() {
        accountUsage() // close out the time spent with the previous set
        // Without the screen signal a night cannot be judged, so nothing else runs either.
        val wantScreen = Store.getSense(this, "sleep") && Store.getSense(this, "screen")
        val wantMotion = wantScreen && Store.getSense(this, "motion")
        val wantLight = wantScreen && Store.getSense(this, "light")
        if (wantScreen) startWatching() else stopWatching()

        if (wantScreen && !screenOn) {
            try {
                val f = IntentFilter().apply {
                    addAction(Intent.ACTION_SCREEN_ON)
                    addAction(Intent.ACTION_SCREEN_OFF)
                }
                if (Build.VERSION.SDK_INT >= 33) registerReceiver(screenCb, f, Context.RECEIVER_NOT_EXPORTED)
                else registerReceiver(screenCb, f)
                screenOn = true
                val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
                Store.addSignal(this, "${System.currentTimeMillis()},${if (pm.isInteractive) 1 else 0}")
            } catch (_: Exception) { screenOn = false }
        } else if (!wantScreen && screenOn) {
            try { unregisterReceiver(screenCb) } catch (_: Exception) {}
            screenOn = false
        }

        if (wantMotion && !motionOn) {
            val s = sm.getDefaultSensor(Sensor.TYPE_ACCELEROMETER, true)
                ?: sm.getDefaultSensor(Sensor.TYPE_ACCELEROMETER)
            if (s != null) {
                // Readings are collected by the sensor chip and handed over every 5 minutes.
                motionOn = sm.registerListener(this, s, SensorManager.SENSOR_DELAY_NORMAL, 300_000_000)
            }
        } else if (!wantMotion && motionOn) {
            flushMotion()
            try {
                sm.getDefaultSensor(Sensor.TYPE_ACCELEROMETER, true)?.let { sm.unregisterListener(this, it) }
                sm.getDefaultSensor(Sensor.TYPE_ACCELEROMETER)?.let { sm.unregisterListener(this, it) }
            } catch (_: Exception) {}
            motionOn = false
        }

        if (wantLight && !lightOn) {
            val s = sm.getDefaultSensor(Sensor.TYPE_LIGHT)
            if (s != null) lightOn = sm.registerListener(this, s, SensorManager.SENSOR_DELAY_NORMAL, 300_000_000)
        } else if (!wantLight && lightOn) {
            try { sm.getDefaultSensor(Sensor.TYPE_LIGHT)?.let { sm.unregisterListener(this, it) } } catch (_: Exception) {}
            lightOn = false
        }

        active.clear()
        active.add("steps")
        if (screenOn) active.add("screen")
        if (motionOn) active.add("motion")
        if (lightOn) active.add("light")
    }

    /** Adds the time since the last call to every sensor that is currently on. */
    private fun accountUsage() {
        val now = System.currentTimeMillis()
        if (lastAcct == 0L || discard) { lastAcct = now; return }
        for (n in active) Store.addUsageSpan(this, n, lastAcct, now)
        lastAcct = now
    }

    /** Wall-clock time of a (possibly batched) sensor event. */
    private fun wallOf(e: SensorEvent): Long =
        System.currentTimeMillis() - (SystemClock.elapsedRealtimeNanos() - e.timestamp) / 1_000_000L

    /** Share of each 5 minute slot in which the phone was moving. */
    private fun onAccel(e: SensorEvent) {
        val bucket = wallOf(e) / BUCKET_MS
        if (bucket != mBucket) { flushMotion(); mBucket = bucket }
        val x = e.values[0]; val y = e.values[1]; val z = e.values[2]
        val mag = Math.sqrt((x * x + y * y + z * z).toDouble())
        mTotal++
        if (Math.abs(mag - 9.81) > 0.6) mMoving++
    }

    private fun flushMotion() {
        if (mBucket >= 0 && mTotal > 0 && watching && !discard) {
            Store.addSignal(this, "${mBucket * BUCKET_MS},M,${mMoving * 100 / mTotal}")
        }
        mTotal = 0; mMoving = 0; mBucket = -1
    }

    /** The light level is only a hint: logged every 5 minutes at most, and when it turns dark or bright. */
    private fun onLight(e: SensorEvent) {
        val t = wallOf(e)
        val lux = e.values[0]
        // The sensor only reports changes, so lights-off must never be skipped.
        val dark = if (lux < 8f) true else if (lux > 15f) false else lastDark
        if (watching && (t - lastLightLog >= BUCKET_MS || dark != lastDark)) {
            lastLightLog = t
            lastDark = dark
            Store.addSignal(this, "$t,L,${e.values[0].toInt()}")
        }
    }

    private fun stopSelfSafely() {
        if (instance === this) instance = null
        handler.removeCallbacks(tick)
        try { sm.unregisterListener(this) } catch (_: Exception) {}
        if (Build.VERSION.SDK_INT >= 24) stopForeground(STOP_FOREGROUND_REMOVE) else @Suppress("DEPRECATION") stopForeground(true)
        stopSelf()
    }

    override fun onDestroy() {
        handler.removeCallbacks(tick)
        try { sm.unregisterListener(this) } catch (_: Exception) {}
        if (instance === this) instance = null
        saveIfNew()
        answerWaiters()
        if (started) {
            accountUsage()
            if (screenOn) { try { unregisterReceiver(screenCb) } catch (_: Exception) {}; screenOn = false }
            if (discard) watching = false else stopWatching() // a clean stop
            started = false
        }
        super.onDestroy()
    }

    companion object {
        const val CHANNEL = "tracking"
        const val NOTIF_ID = 1001
        const val ACTION_STOP = "app.nadavara.STOP"
        const val ACTION_REFRESH = "app.nadavara.REFRESH"
        const val BUCKET_MS = 5 * 60 * 1000L

        /** Set by "delete all my data": a service that is still shutting down must not write again. */
        @Volatile var discard = false

        /** Newest number the running service knows, or null. */
        fun latestNumber(): Long? = instance?.latest?.takeIf { it > 0L }

        /** Android's start number. It also rises when only Android itself restarts. */
        fun bootNumber(c: Context): Int =
            try { Settings.Global.getInt(c.contentResolver, Settings.Global.BOOT_COUNT, -1) } catch (_: Exception) { -1 }

        /** The running service, if any. Only used on the main thread. */
        private var instance: StepService? = null

        /**
         * Makes sure the newest step number is saved, then runs [done].
         * If counting is on but the phone has killed the service, it is started again.
         */
        fun fresh(c: Context, done: () -> Unit) {
            val s = instance
            if (s != null) { s.whenFresh(done); return }
            if (!Store.isTrackingOn(c)) { done(); return }
            try { start(c) } catch (_: Exception) { done(); return }
            // Give the service a moment to start and receive its first number.
            Handler(Looper.getMainLooper()).postDelayed({
                val again = instance
                if (again != null) again.whenFresh(done) else done()
            }, 600L)
        }

        /** Tells a running service that a sensor switch changed. Does nothing when counting is off. */
        fun refresh(c: Context) {
            if (!Store.isTrackingOn(c)) return
            try {
                val i = Intent(c, StepService::class.java).setAction(ACTION_REFRESH)
                if (Build.VERSION.SDK_INT >= 26) c.startForegroundService(i) else c.startService(i)
            } catch (_: Exception) { /* applied the next time counting starts */ }
        }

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
