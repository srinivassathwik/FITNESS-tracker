package app.nadavara.nadavara

import android.Manifest
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.location.Location
import android.location.LocationListener
import android.location.LocationManager
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.provider.Settings
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    private val ch = "app.nadavara/tracker"
    private var pendingResult: MethodChannel.Result? = null
    private var pendingPerms: List<String> = emptyList()

    private fun runtimePerm(name: String): String? = when (name) {
        "activity" -> if (Build.VERSION.SDK_INT >= 29) Manifest.permission.ACTIVITY_RECOGNITION else null
        "notifications" -> if (Build.VERSION.SDK_INT >= 33) Manifest.permission.POST_NOTIFICATIONS else null
        "location" -> Manifest.permission.ACCESS_FINE_LOCATION
        else -> null
    }

    /** granted / denied (can still ask) / blocked (must use Settings) */
    private fun status(name: String): String {
        val p = runtimePerm(name) ?: return "granted"
        if (checkSelfPermission(p) == PackageManager.PERMISSION_GRANTED) return "granted"
        if (Store.wasAsked(this, p) && !shouldShowRequestPermissionRationale(p)) return "blocked"
        return "denied"
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger

        MethodChannel(messenger, ch).setMethodCallHandler { call, result ->
            when (call.method) {
                "hasStepSensor" -> {
                    val sm = getSystemService(Context.SENSOR_SERVICE) as SensorManager
                    result.success(sm.getDefaultSensor(Sensor.TYPE_STEP_COUNTER) != null)
                }
                "hasAccelerometer" -> {
                    val sm = getSystemService(Context.SENSOR_SERVICE) as SensorManager
                    result.success(sm.getDefaultSensor(Sensor.TYPE_ACCELEROMETER) != null)
                }
                "isTracking" -> result.success(Store.isTrackingOn(this))
                "startTracking" -> {
                    try { StepService.start(this); result.success(true) }
                    catch (e: Exception) { result.error("start_failed", e.message, null) }
                }
                "stopTracking" -> { StepService.stop(this); result.success(true) }
                "permissionStatus" -> result.success(status(call.argument<String>("name") ?: ""))
                "requestPermission" -> {
                    val name = call.argument<String>("name") ?: ""
                    val p = runtimePerm(name)
                    if (p == null || status(name) == "granted") { result.success("granted") }
                    else if (pendingResult != null) { result.error("busy", "Another request is open", null) }
                    else {
                        pendingResult = result
                        pendingPerms = listOf(name)
                        Store.markAsked(this, p)
                        requestPermissions(arrayOf(p), 77)
                    }
                }
                "getSense" -> result.success(
                    listOf("sleep", "screen", "motion", "light", "gps").associateWith { Store.getSense(this, it) })
                "setSense" -> {
                    Store.setSense(this, call.argument<String>("name") ?: "", call.argument<Boolean>("on") ?: false)
                    StepService.refresh(this)
                    result.success(true)
                }
                "readSignals" -> result.success(Store.readSignals(this))
                "clearSignals" -> {
                    Store.clearSignalsUpTo(this, (call.argument<Number>("upToMs") ?: 0).toLong())
                    result.success(true)
                }
                "eraseSensing" -> {
                    StepService.discard = true
                    Store.eraseAll(this)
                    File(cacheDir, "exports").deleteRecursively() // copies left by "Export"
                    result.success(true)
                }
                "readUsage" -> {
                    val sm = getSystemService(Context.SENSOR_SERVICE) as SensorManager
                    fun sensor(type: Int, wake: Boolean) =
                        (if (wake) sm.getDefaultSensor(type, true) else null) ?: sm.getDefaultSensor(type)
                    val step = sensor(Sensor.TYPE_STEP_COUNTER, false)
                    val accel = sensor(Sensor.TYPE_ACCELEROMETER, true)
                    val light = sensor(Sensor.TYPE_LIGHT, false)
                    result.success(mapOf(
                        "usage" to Store.readUsage(this),
                        // mA the phone says the sensor uses; -1 = unknown
                        "power" to mapOf(
                            "steps" to (step?.power?.toDouble() ?: -1.0),
                            "motion" to (accel?.power?.toDouble() ?: -1.0),
                            "light" to (light?.power?.toDouble() ?: -1.0)),
                        "present" to mapOf(
                            "steps" to (step != null), "motion" to (accel != null), "light" to (light != null),
                            "screen" to true,
                            "gps" to packageManager.hasSystemFeature(PackageManager.FEATURE_LOCATION_GPS))))
                }
                "readSnapshots" -> StepService.fresh(this) {
                    result.success(Store.readSnapshots(this).map { it.toList() })
                }
                "clearSnapshots" -> {
                    Store.clearUpTo(this, (call.argument<Number>("upToMs") ?: 0).toLong())
                    result.success(true)
                }
                // A running service may hold steps that were not handed over yet: ask it first.
                "currentCounter" -> StepService.fresh(this) {
                    val n = StepService.latestNumber()
                    if (n != null) result.success(n) else readCounterOnce(result)
                }
                "phoneRun" -> result.success(
                    listOf(StepService.bootNumber(this).toLong(), android.os.SystemClock.elapsedRealtime()))
                "openAppSettings" -> {
                    startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                        Uri.parse("package:$packageName")).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                    result.success(true)
                }
                "batteryUnrestricted" -> {
                    val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
                    result.success(pm.isIgnoringBatteryOptimizations(packageName))
                }
                "requestBatteryUnrestricted" -> {
                    try {
                        startActivity(Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS,
                            Uri.parse("package:$packageName")))
                        result.success(true)
                    } catch (e: Exception) {
                        try {
                            startActivity(Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS))
                            result.success(true)
                        } catch (e2: Exception) { result.success(false) }
                    }
                }
                "shareFile" -> {
                    try {
                        val name = call.argument<String>("name") ?: "export.csv"
                        val text = call.argument<String>("text") ?: ""
                        val dir = File(cacheDir, "exports"); dir.mkdirs()
                        val f = File(dir, name.replace(Regex("[^A-Za-z0-9._-]"), "_"))
                        f.writeText(text)
                        val uri = FileProvider.getUriForFile(this, "$packageName.fileprovider", f)
                        val send = Intent(Intent.ACTION_SEND).setType("text/csv")
                            .putExtra(Intent.EXTRA_STREAM, uri)
                            .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                        startActivity(Intent.createChooser(send, "Save or share"))
                        result.success(true)
                    } catch (e: Exception) { result.error("share_failed", e.message, null) }
                }
                else -> result.notImplemented()
            }
        }

        EventChannel(messenger, "app.nadavara/accel").setStreamHandler(object : EventChannel.StreamHandler {
            private var l: SensorEventListener? = null
            override fun onListen(args: Any?, sink: EventChannel.EventSink) {
                val sm = getSystemService(Context.SENSOR_SERVICE) as SensorManager
                val s = sm.getDefaultSensor(Sensor.TYPE_ACCELEROMETER)
                if (s == null) { sink.error("no_sensor", "No accelerometer", null); return }
                l = object : SensorEventListener {
                    override fun onSensorChanged(e: SensorEvent) {
                        sink.success(listOf(e.timestamp / 1e9, e.values[0].toDouble(),
                            e.values[1].toDouble(), e.values[2].toDouble()))
                    }
                    override fun onAccuracyChanged(s: Sensor?, a: Int) {}
                }
                sm.registerListener(l, s, SensorManager.SENSOR_DELAY_GAME)
            }
            override fun onCancel(args: Any?) {
                val sm = getSystemService(Context.SENSOR_SERVICE) as SensorManager
                l?.let { sm.unregisterListener(it) }; l = null
            }
        })

        EventChannel(messenger, "app.nadavara/gps").setStreamHandler(object : EventChannel.StreamHandler {
            private var l: LocationListener? = null
            private var gpsSince = 0L
            @Suppress("MissingPermission")
            override fun onListen(args: Any?, sink: EventChannel.EventSink) {
                if (status("location") != "granted") { sink.error("no_permission", "Location not allowed", null); return }
                val lm = getSystemService(Context.LOCATION_SERVICE) as LocationManager
                if (!lm.isProviderEnabled(LocationManager.GPS_PROVIDER)) {
                    sink.error("gps_off", "GPS is turned off", null); return
                }
                l = object : LocationListener {
                    override fun onLocationChanged(loc: Location) {
                        sink.success(listOf(loc.latitude, loc.longitude,
                            if (loc.hasAccuracy()) loc.accuracy.toDouble() else 999.0, loc.time))
                    }
                    @Deprecated("Deprecated in Java") override fun onStatusChanged(p: String?, s: Int, e: android.os.Bundle?) {}
                    override fun onProviderDisabled(p: String) { sink.error("gps_off", "GPS was turned off", null) }
                    override fun onProviderEnabled(p: String) {}
                }
                lm.requestLocationUpdates(LocationManager.GPS_PROVIDER, 2000L, 0f, l!!, Looper.getMainLooper())
                // Keeps location flowing when the screen turns off.
                WorkoutService.start(this@MainActivity)
                gpsSince = System.currentTimeMillis()
            }
            override fun onCancel(args: Any?) {
                val lm = getSystemService(Context.LOCATION_SERVICE) as LocationManager
                l?.let { lm.removeUpdates(it) }; l = null
                WorkoutService.stop(this@MainActivity)
                if (gpsSince > 0L) {
                    Store.addUsageSpan(this@MainActivity, "gps", gpsSince, System.currentTimeMillis())
                    gpsSince = 0L
                }
            }
        })
    }

    private fun readCounterOnce(result: MethodChannel.Result) {
        val sm = getSystemService(Context.SENSOR_SERVICE) as SensorManager
        val s = sm.getDefaultSensor(Sensor.TYPE_STEP_COUNTER)
        if (s == null) { result.success(null); return }
        val h = Handler(Looper.getMainLooper())
        var done = false
        val l = object : SensorEventListener {
            override fun onSensorChanged(e: SensorEvent) {
                if (done || e.values[0] <= 0f) return // 0 is not a real number yet, wait for the next
                done = true; sm.unregisterListener(this); result.success(e.values[0].toLong())
            }
            override fun onAccuracyChanged(s: Sensor?, a: Int) {}
        }
        sm.registerListener(l, s, SensorManager.SENSOR_DELAY_FASTEST)
        h.postDelayed({
            if (!done) { done = true; sm.unregisterListener(l); result.success(null) }
        }, 2000)
    }

    override fun onRequestPermissionsResult(code: Int, perms: Array<out String>, res: IntArray) {
        super.onRequestPermissionsResult(code, perms, res)
        if (code == 77) {
            val r = pendingResult; val name = pendingPerms.firstOrNull() ?: ""
            pendingResult = null; pendingPerms = emptyList()
            r?.success(status(name))
        }
    }
}
