package app.nadavara.nadavara

import android.app.Application
import android.content.Context
import android.content.Intent
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorManager
import androidx.test.core.app.ApplicationProvider
import org.junit.Assert.*
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.Robolectric
import org.robolectric.RobolectricTestRunner
import org.robolectric.Shadows.shadowOf
import org.robolectric.android.controller.ServiceController
import org.robolectric.shadows.SensorEventBuilder
import org.robolectric.shadows.ShadowSensor

@RunWith(RobolectricTestRunner::class)
class StepServiceTest {
    private lateinit var app: Application
    private lateinit var sm: SensorManager
    private lateinit var step: Sensor
    private lateinit var accel: Sensor
    private lateinit var light: Sensor

    @Before fun setUp() {
        app = ApplicationProvider.getApplicationContext()
        StepService.discard = false
        sm = app.getSystemService(Context.SENSOR_SERVICE) as SensorManager
        step = ShadowSensor.newInstance(Sensor.TYPE_STEP_COUNTER)
        accel = ShadowSensor.newInstance(Sensor.TYPE_ACCELEROMETER)
        light = ShadowSensor.newInstance(Sensor.TYPE_LIGHT)
        for (s in listOf(step, accel, light)) shadowOf(sm).addSensor(s)
    }

    private fun start(): ServiceController<StepService> =
        Robolectric.buildService(StepService::class.java, Intent()).create().startCommand(0, 1)

    private fun refresh(c: ServiceController<StepService>) =
        c.get().onStartCommand(Intent().setAction(StepService.ACTION_REFRESH), 0, 2)

    private fun event(s: Sensor, vararg v: Float): SensorEvent =
        SensorEventBuilder.newBuilder().setSensor(s).setValues(v)
            .setTimestamp(android.os.SystemClock.elapsedRealtimeNanos()).build()

    private fun kinds() = Store.readSignals(app).map { it.split(",")[1] }
    private fun screen(on: Boolean) {
        app.sendBroadcast(Intent(if (on) Intent.ACTION_SCREEN_ON else Intent.ACTION_SCREEN_OFF))
        shadowOf(android.os.Looper.getMainLooper()).idle()
    }

    @Test fun startCountsStepsAndMarksTheLog() {
        val c = start()
        assertTrue(Store.isTrackingOn(app))
        assertEquals("S", kinds().first())
        c.get().onSensorChanged(event(step, 1000f))
        assertEquals(1000L, Store.readSnapshots(app).last()[1])
        c.destroy()
        assertEquals("E", kinds().last())
    }

    @Test fun motionAndLightAreOffByDefault() {
        val c = start()
        assertTrue(shadowOf(sm).hasListener(c.get(), step))
        assertFalse(shadowOf(sm).hasListener(c.get(), accel))
        assertFalse(shadowOf(sm).hasListener(c.get(), light))
        c.destroy()
    }

    @Test fun switchingMotionNeverDisturbsStepCounting() {
        val c = start()
        Store.setSense(app, "motion", true); refresh(c)
        assertTrue(shadowOf(sm).hasListener(c.get(), accel))
        assertTrue(shadowOf(sm).hasListener(c.get(), step))
        Store.setSense(app, "motion", false); refresh(c)
        assertFalse(shadowOf(sm).hasListener(c.get(), accel))
        assertTrue(shadowOf(sm).hasListener(c.get(), step))
        c.get().onSensorChanged(event(step, 1234f))
        assertEquals(1234L, Store.readSnapshots(app).last()[1])
        c.destroy()
    }

    @Test fun aSecondStartKeepsTheExtraSensorsRunning() {
        Store.setSense(app, "motion", true)
        val c = start()
        c.get().onStartCommand(Intent(), 0, 3)
        assertTrue(shadowOf(sm).hasListener(c.get(), accel))
        assertTrue(shadowOf(sm).hasListener(c.get(), step))
        assertEquals(1, kinds().count { it == "S" })
        c.destroy()
    }

    @Test fun screenOnAndOffAreLoggedOnlyWhileSwitchedOn() {
        val c = start()
        screen(false); screen(true)
        assertEquals(listOf("0", "1"), kinds().takeLast(2))
        Store.setSense(app, "screen", false); refresh(c)
        assertEquals("E", kinds().last())
        val n = kinds().size
        screen(false); screen(true)
        assertEquals(n, kinds().size)
        Store.setSense(app, "screen", true); refresh(c)
        assertTrue(kinds().drop(n).contains("S"))
        c.destroy()
        screen(true) // receiver is gone: must not crash or log
        assertEquals("E", kinds().last())
    }

    @Test fun sleepOffStopsAllHintsButNotSteps() {
        Store.setSense(app, "motion", true); Store.setSense(app, "light", true)
        val c = start()
        Store.setSense(app, "sleep", false); refresh(c)
        assertFalse(shadowOf(sm).hasListener(c.get(), accel))
        assertFalse(shadowOf(sm).hasListener(c.get(), light))
        assertTrue(shadowOf(sm).hasListener(c.get(), step))
        c.destroy()
    }

    @Test fun aKilledServiceMarksTheGapAsNotWatched() {
        Store.addSignal(app, "1000,1") // last line of a run that never ended cleanly
        val c = start()
        val s = Store.readSignals(app).first { it.contains(",S,") }.split(",")
        assertEquals("1", s[2]); assertEquals("1000", s[3])
        c.destroy()
    }

    @Test fun lightsOffIsNeverSkipped() {
        Store.setSense(app, "light", true)
        val c = start()
        c.get().onSensorChanged(event(light, 200f))
        c.get().onSensorChanged(event(light, 180f)) // same state seconds later: skipped
        c.get().onSensorChanged(event(light, 1f))   // lights off: logged at once
        val l = Store.readSignals(app).filter { it.contains(",L,") }.map { it.substringAfterLast(",") }
        assertEquals(listOf("200", "1"), l)
        c.destroy()
    }

    @Test fun motionShareIsWrittenPerSlot() {
        Store.setSense(app, "motion", true)
        val c = start()
        repeat(3) { c.get().onSensorChanged(event(accel, 0f, 0f, 9.81f)) }
        c.get().onSensorChanged(event(accel, 6f, 6f, 9.81f))
        Store.setSense(app, "motion", false); refresh(c)
        assertEquals("25", Store.readSignals(app).first { it.contains(",M,") }.substringAfterLast(","))
        c.destroy()
    }

    @Test fun eraseWinsAgainstAServiceStillShuttingDown() {
        val c = start()
        c.get().onSensorChanged(event(step, 500f))
        Store.setSense(app, "motion", true)
        StepService.discard = true
        Store.eraseAll(app)
        c.destroy()
        assertTrue(Store.readSnapshots(app).isEmpty())
        assertTrue(Store.readSignals(app).isEmpty())
        assertTrue(Store.readUsage(app).isEmpty())
        assertFalse(Store.getSense(app, "motion"))
        val again = start() // a new start records normally again
        again.get().onSensorChanged(event(step, 700f))
        assertEquals(1, Store.readSnapshots(app).size)
        again.destroy()
    }

    @Test fun phoneWithoutSensorsDoesNotCrash() {
        for (s in listOf(accel, light)) shadowOf(sm).removeSensor(s)
        Store.setSense(app, "motion", true); Store.setSense(app, "light", true)
        val c = start()
        assertTrue(Store.isTrackingOn(app))
        c.destroy()
        shadowOf(sm).removeSensor(step)
        start()
        assertFalse(Store.isTrackingOn(app))
    }

    @Test fun usageIsSplitAtMidnightAndRefusesNonsense() {
        val cal = java.util.Calendar.getInstance().apply {
            set(java.util.Calendar.HOUR_OF_DAY, 0); set(java.util.Calendar.MINUTE, 0)
            set(java.util.Calendar.SECOND, 0); set(java.util.Calendar.MILLISECOND, 0)
        }
        val midnight = cal.timeInMillis
        Store.addUsageSpan(app, "steps", midnight - 3_600_000, midnight + 1_800_000)
        assertEquals(setOf(3_600_000L, 1_800_000L), Store.readUsage(app)["steps"]!!.values.toSet())
        Store.addUsageSpan(app, "light", midnight, midnight - 1)
        Store.addUsageSpan(app, "light", midnight - 72 * 3_600_000L, midnight)
        assertNull(Store.readUsage(app)["light"])
    }

    /** Exactly what version 1.0 left on the phone: must survive an update untouched. */
    @Test fun updateFromVersion1KeepsReadingsAndResumesCounting() {
        app.getSharedPreferences("nadavara_native", Context.MODE_PRIVATE).edit()
            .putBoolean("tracking_on", true).putBoolean("asked_activity", true)
            .putString("snaps", "1000,500;2000,650").commit()
        BootReceiver().onReceive(app, Intent(Intent.ACTION_MY_PACKAGE_REPLACED))
        assertEquals(StepService::class.java.name, shadowOf(app).nextStartedService.component!!.className)
        val c = start()
        c.get().onSensorChanged(event(step, 700f))
        assertEquals(listOf(500L, 650L, 700L), Store.readSnapshots(app).map { it[1] })
        assertTrue(Store.wasAsked(app, "activity"))
        assertTrue(Store.getSense(app, "gps"))
        c.destroy()
    }

    @Test fun updateDoesNotStartCountingWhenItWasOff() {
        BootReceiver().onReceive(app, Intent(Intent.ACTION_MY_PACKAGE_REPLACED))
        assertNull(shadowOf(app).nextStartedService)
    }

    private fun saved() = Store.readSnapshots(app).map { it[1] }

    @Test fun theTimerNeverSavesAnOldNumberWithANewTime() {
        val c = start()
        c.get().onSensorChanged(event(step, 1000f))
        val before = Store.readSnapshots(app).last()
        // Five minutes later the timer runs. Until the phone has delivered its waiting
        // readings nothing may be written.
        shadowOf(android.os.Looper.getMainLooper()).idleFor(java.time.Duration.ofMinutes(5))
        val after = Store.readSnapshots(app)
        assertTrue(after.size <= 2) // only the confirmed reading may be added
        assertEquals(before[1], after.last()[1])
        c.destroy()
    }

    @Test fun waitingReadingsAreSavedAsSoonAsTheyArrive() {
        val c = start()
        c.get().onSensorChanged(event(step, 1000f))
        c.get().onSensorChanged(event(step, 1040f)) // within the same minute: not saved yet
        assertEquals(listOf(1000L), saved())
        c.get().onFlushCompleted(step)
        assertEquals(listOf(1000L, 1040L), saved())
        c.get().onFlushCompleted(step) // nothing new: nothing written
        c.get().onFlushCompleted(accel)
        assertEquals(2, saved().size)
        c.destroy()
    }

    @Test fun openingTheAppGetsTheNewestSteps() {
        val c = start()
        c.get().onSensorChanged(event(step, 1000f))
        c.get().onSensorChanged(event(step, 1025f))
        var answers = 0
        StepService.fresh(app) { answers++; assertEquals(1025L, saved().last()) }
        shadowOf(android.os.Looper.getMainLooper()).idleFor(java.time.Duration.ofSeconds(3))
        assertEquals(1, answers) // answered exactly once
        c.destroy()
    }

    @Test fun stepsAreKeptWithTheTimeTheyHappened() {
        val c = start()
        val now = System.currentTimeMillis()
        android.os.SystemClock.setCurrentTimeMillis(3 * 3_600_000L)
        fun at(ago: Long, v: Float) = SensorEventBuilder.newBuilder().setSensor(step).setValues(floatArrayOf(v))
            .setTimestamp(android.os.SystemClock.elapsedRealtimeNanos() - ago * 1_000_000L).build()
        c.get().onSensorChanged(at(30 * 60_000L, 1000f)) // half an hour ago, delivered late
        val t = Store.readSnapshots(app).last()[0]
        assertTrue("saved ${'$'}{now - t} ms ago", now - t in 29 * 60_000L..31 * 60_000L)
        c.get().onSensorChanged(at(-60_000L, 1100f)) // a time in the future cannot be right
        c.get().onFlushCompleted(step)
        assertTrue(Store.readSnapshots(app).last()[0] <= System.currentTimeMillis())
        c.destroy()
    }

    @Test fun aKilledServiceIsStartedAgainWhenTheAppOpens() {
        Store.setTrackingOn(app, true) // switch says on, but nothing is running
        var answered = false
        StepService.fresh(app) { answered = true }
        assertEquals(StepService::class.java.name, shadowOf(app).nextStartedService.component!!.className)
        shadowOf(android.os.Looper.getMainLooper()).idleFor(java.time.Duration.ofSeconds(1))
        assertTrue(answered)
        Store.setTrackingOn(app, false)
        StepService.fresh(app) {}
        assertNull(shadowOf(app).nextStartedService) // off stays off
    }

    @Test fun aFalseZeroIsNeverSaved() {
        val c = start()
        c.get().onSensorChanged(event(step, 0f))
        c.get().onFlushCompleted(step)
        assertTrue(Store.readSnapshots(app).isEmpty())
        c.get().onSensorChanged(event(step, 155700f))
        c.get().onSensorChanged(event(step, 0f))
        c.get().onFlushCompleted(step)
        assertEquals(setOf(155700L), saved().toSet())
        c.destroy()
    }

    @Test fun everyReadingCarriesTheRestartNumber() {
        android.provider.Settings.Global.putInt(app.contentResolver, android.provider.Settings.Global.BOOT_COUNT, 41)
        val c = start()
        c.get().onSensorChanged(event(step, 900f))
        assertEquals(41L, Store.readSnapshots(app).last()[2])
        c.destroy()
        // Clearing keeps the number, and readings from older versions still work.
        assertTrue(Store.readSnapshots(app).last()[3] >= 0L) // and how long the phone has been on
        Store.addSnapshot(app, System.currentTimeMillis() + 5000, 950, 41, 777)
        Store.clearUpTo(app, System.currentTimeMillis() + 1000)
        assertEquals(listOf(950L, 41L, 777L), Store.readSnapshots(app).single().drop(1))
        app.getSharedPreferences("nadavara_native", Context.MODE_PRIVATE).edit()
            .putString("snaps", "1000,500;2000,650,41,99").putInt("snaps_n", 2).commit()
        assertEquals(listOf(2, 4), Store.readSnapshots(app).map { it.size })
    }

    @Test fun signalLogStaysBounded() {
        for (i in 1..6100) Store.addSignal(app, "$i,0")
        val s = Store.readSignals(app)
        assertTrue(s.size <= 6000)
        assertEquals("6100,0", s.last())
    }
}
