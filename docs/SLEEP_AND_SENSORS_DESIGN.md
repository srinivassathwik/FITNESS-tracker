# Design: automatic sleep suggestion and sensor battery view

## 1. Requirements
Functional
- F1 Suggest last night's bedtime and wake time from on-phone signals; the person confirms (Accept / Edit / Dismiss). Nothing is saved without a tap.
- F2 Signals: screen on/off, step counter (already collected), motion (accelerometer), light. Each can be switched on/off in Settings. Motion and light default OFF (battery).
- F3 A "Sensor battery use" screen: per sensor hours on and estimated mAh today and over 7 days, a ranked bar chart, a total chart, a High/Medium/Low label, and a switch to stop each sensor right there.
Non-functional
- N1 Offline, no new permissions, no INTERNET. Data stays on the phone.
- N2 No change to step counting accuracy or existing features.
- N3 Honest: estimates are labelled estimates; light is never used to veto sleep (pocket, pillow, morning sun).
Constraints: free, Android 9+, Flutter + Kotlin, only existing dependencies.

## 2. High-level design
Kotlin (StepService, running only while counting is ON)
- Screen receiver (dynamic, ACTION_SCREEN_ON/OFF) -> event log lines "t,0|1"
- Accelerometer (SENSOR_DELAY_NORMAL, hardware batching up to 5 min) -> per 5-minute "moving ratio" -> "t,M,percent"
- Light (SENSOR_DELAY_NORMAL, batched, logged at most every 5 min) -> "t,L,lux"
- Service start / clean stop markers -> "t,S" / "t,E" (a start not preceded by a clean stop means the service was killed: that time is UNKNOWN, never counted as sleep)
- Usage accounting: milliseconds each sensor was switched on, per day, split at midnight
Dart (pure, tested)
- detectSleep(): finds the longest quiet stretch (>= 3 h) in 18:00 -> 14:00, using awake evidence from screen (>= 90 s), steps (>= 20 in a gap), motion (>= 20 % moving), unknown service gaps
- sensor_usage: mAh = hours on x the power rating the phone reports for that sensor (Sensor.getPower); GPS uses an assumed 30 mA; screen events ~0
Storage: event log in SharedPreferences (capped), usage counters per day, sensor switches in SharedPreferences; accepted sleep goes to the existing `sleep` table.

## 3. Trade-offs
- Event-driven log, not periodic polling: the phone sleeps overnight; timers do not fire, events do.
- Motion is evidence of being awake only; stillness alone proves nothing (phone left on a desk), so screen and steps must also be quiet.
- Light is support only (shown as "room was dark"), never a veto.
- Per-sensor battery is an ESTIMATE; Android gives apps no exact per-sensor drain. Batching makes real use lower, so figures are upper bounds.
- Everything is switchable; the default set (screen + steps) costs almost nothing.

## 4. Test plan (pyramid)
Unit (many, fast): detector scenarios: normal night; phone-in-bed scrolling; bathroom trip; peek notification; night-shift worker; nap-only; killed service gap; motion on/off; light misleading; no data; boundaries (exactly 3 h); midnight crossing; counter reboot. Usage maths: split at midnight, rating thresholds, totals, missing power.
Integration: controller with FakeTracker + in-memory DB: suggestion appears, Accept saves a sleep row, Dismiss hides it, switches persist, nothing saved without a tap.
Widget: Settings switches, suggestion card, usage screen (empty, normal, high-use state).
Static: analyzer clean; diff checked line by line for removed lines; Kotlin compiles in release build; privacy test (permissions unchanged, no INTERNET).
Manual (phone, in guide): sleep one night with each sensor combination; compare suggestion with reality; turn sensors on/off and watch the usage screen.

## 5. Revisit later
Naps, shift work windows, Health Connect sleep import, per-sensor sampling rate options.
