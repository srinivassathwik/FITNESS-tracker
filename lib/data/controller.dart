/// The app's single source of truth. Screens read from here and call its
/// methods; it talks to the database and the Android bridge.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';

import '../domain/coach.dart';
import '../domain/health.dart';
import '../domain/insights.dart';
import '../domain/profile.dart';
import '../domain/sensor_usage.dart';
import '../domain/sleep_detect.dart';
import '../domain/step_log.dart';
import '../platform/tracker.dart';
import 'db.dart';

enum StartResult { started, noSensor, permissionDenied, permissionBlocked, failed }

class AppController extends ChangeNotifier {
  AppController(this.db, this.tracker, {DateTime Function()? clock})
      : _clock = clock ?? DateTime.now;

  final AppDb db;
  final Tracker tracker;
  final DateTime Function() _clock;

  DateTime get now => _clock();

  // ---- state -------------------------------------------------------------
  bool loading = true;

  /// Set when loading or syncing failed; the UI shows a retry card.
  String? loadError;

  UserProfile? profile;
  int goal = 8000;
  String themeMode = 'system'; // system, light, dark
  bool onboardingDone = false;
  bool trackingOn = false;
  bool hasStepSensor = true;
  bool hasAccelerometer = true;
  Map<String, Perm> perms = {};
  bool batteryOk = false;
  Confidence? confidence; // from the last accuracy check
  String? confidenceDate;

  Map<String, int> steps = {};
  Map<String, int> activeSec = {};
  List<SleepRecord> sleep = [];
  List<WorkoutRecord> workouts = [];
  List<MapEntry<String, double>> weights = [];

  /// Which sensors the person allowed: sleep (master), screen, motion, light.
  Map<String, bool> sense = {'sleep': true, 'screen': true, 'motion': false, 'light': false, 'gps': true};

  /// Sleep guesses waiting for Accept or Dismiss: (date of waking, guess).
  List<(String, SleepSuggestion)> suggestions = [];

  // ---- loading -----------------------------------------------------------
  Future<void> init() async {
    loading = true;
    loadError = null;
    notifyListeners();
    try {
      profile = await db.loadProfile();
      goal = (await db.getInt('goal', 8000)).clamp(1000, 50000);
      themeMode = await db.getKv('theme') ?? 'system';
      if (!{'system', 'light', 'dark'}.contains(themeMode)) themeMode = 'system';
      onboardingDone = (await db.getKv('onboarded')) == '1' && profile != null;
      hasStepSensor = await tracker.hasStepSensor();
      hasAccelerometer = await tracker.hasAccelerometer();
      await _loadPerms();
      trackingOn = await tracker.isTracking();
      final cf = await db.getKv('confidence');
      confidence = Confidence.values.where((e) => e.name == cf).firstOrNull;
      confidenceDate = await db.getKv('confidence_date');
      await sync();
    } catch (e) {
      loadError = 'We could not load your data. ${e is TrackerError ? e.message : ''}'.trim();
    }
    loading = false;
    notifyListeners();
  }

  Future<void> _loadPerms() async {
    perms = {
      for (final n in ['activity', 'notifications', 'location'])
        n: await tracker.permission(n)
    };
    batteryOk = await tracker.batteryUnrestricted();
  }

  /// Reads saved counter snapshots, turns them into daily totals, stores them
  /// and refreshes the numbers on screen.
  Future<void> sync() => _oneAtATime(_sync);

  Completer<void>? _taking;

  /// Step readings are taken by one task at a time. Two at once would both add the
  /// same steps. Runs right away when nothing else is busy.
  Future<void> _oneAtATime(Future<void> Function() task) async {
    while (_taking != null) {
      await _taking!.future;
    }
    final me = _taking = Completer<void>();
    try {
      await task();
    } finally {
      _taking = null;
      me.complete();
    }
  }

  /// Moves waiting readings into the daily totals. True when there were any.
  Future<bool> _takeReadings() async {
    final snaps = await tracker.readSnapshots();
    if (snaps.isEmpty) return false;
    final result = processSnapshots(snaps, await db.lastSnapshot(),
        allowance: await db.stepAllowance(),
        low: await db.lowSnapshot(),
        before: await db.beforeSnapshot(),
        addedSince: await db.stepsAddedSince(),
        nowMs: now.millisecondsSinceEpoch);
    await db.applyStepResult(result);
    if (result.last != null) await tracker.clearSnapshots(result.seenTo);
    return result.steps.isNotEmpty;
  }

  /// A saved day that no person could have walked, left by the restart mistake in
  /// versions before 1.1.4. Null when all days look possible.
  String? oddDay;

  Future<void> _findOddDay() async {
    oddDay = null;
    for (final d in steps.keys.toList()..sort((a, b) => b.compareTo(a))) {
      final n = steps[d]!;
      // Real days this long (a marathon is about 50,000) have hours of active time.
      if (n <= 40000 || (activeSec[d] ?? 0) >= n / 5) continue;
      if (await db.getKv('odd_ok_$d') != null) continue;
      oddDay = d;
      return;
    }
  }

  /// Saves the right number for a day that was counted wrongly.
  Future<void> correctDay(String date, int right) async {
    if (right < 0 || right > 100000) throw ArgumentError('0 to 100,000 steps');
    await sync(); // first take in what is still waiting, so it is not added on top
    await _oneAtATime(() => db.setDaySteps(date, right));
    await sync();
  }

  /// The person says the number is right: never ask about this day again.
  Future<void> keepDay(String date) async {
    await db.setKv('odd_ok_$date', '1');
    await _findOddDay();
    notifyListeners();
  }

  /// Raw step readings as text, to find out what went wrong. Only leaves the phone if
  /// the person shares the file.
  Future<void> shareStepReport() async {
    final text = 'NadavaRa step report ${dateKey(now)}\n'
        'time,counter,start number,phone on for (ms),what the app did\n${await db.stepTrace()}\n';
    await tracker.shareFile('nadavara-steps-${dateKey(now)}.csv', text);
  }

  bool _liveBusy = false;

  /// Light refresh of only the step numbers, used every few seconds while the
  /// Today screen is open.
  Future<void> refreshSteps() async {
    if (_liveBusy || !trackingOn || loading) return;
    _liveBusy = true;
    try {
      await _oneAtATime(() async {
        if (!await _takeReadings()) return;
        final today = now;
        final from = dateKey(DateTime(today.year, today.month, today.day - 1));
        final to = dateKey(today);
        steps = {...steps, ...await db.stepsBetween(from, to)};
        activeSec = {...activeSec, ...await db.activeSecBetween(from, to)};
        notifyListeners();
      });
    } catch (_) {
      // the normal refresh reports problems; this one just tries again
    } finally {
      _liveBusy = false;
    }
  }

  Future<void> _sync() async {
    try {
      await _takeReadings();
      final on = await tracker.isTracking();
      if (!on && trackingOn) {
        // Switched off from the notification: next start is a fresh baseline.
        await db.clearLastSnapshot();
      }
      trackingOn = on;
      await _reload();
      await _findOddDay();
      await _refreshSense();
      await _refreshSuggestions();
      loadError = null;
    } catch (e) {
      loadError = 'We could not update your steps. ${e is TrackerError ? e.message : ''}'.trim();
    }
    notifyListeners();
    // Extra, so it runs after the steps are already on screen.
    final before = usageAlert;
    await _refreshUsageAlert();
    if (before != null || usageAlert != null) notifyListeners();
  }

  Future<void> _reload() async {
    final today = now;
    final from = dateKey(DateTime(today.year, today.month, today.day - 400));
    final to = dateKey(today);
    steps = await db.stepsBetween(from, to);
    activeSec = await db.activeSecBetween(from, to);
    sleep = await db.sleepBetween(from, to);
    workouts = await db.workouts();
    weights = await db.weights();
  }

  // ---- sleep detection -----------------------------------------------------
  Future<void> _refreshSense() async {
    try {
      final s = await tracker.senseSettings();
      if (s.isNotEmpty) sense = {...sense, ...s};
    } catch (_) {
      // keep what we had; the switches are not critical to counting
    }
  }

  /// Looks at the saved signals for the last two mornings. Never saves anything.
  Future<void> _refreshSuggestions() async {
    try {
      if (sense['sleep'] != true || sense['screen'] != true) {
        suggestions = [];
        return;
      }
      final lines = await tracker.readSignals();
      if (lines.isEmpty) {
        suggestions = [];
        return;
      }
      final t = now;
      final signals = parseSignals(lines, nowMs: t.millisecondsSinceEpoch);
      final have = {for (final s in sleep) s.date};
      final out = <(String, SleepSuggestion)>[];
      for (var back = 0; back < 2; back++) {
        final d = DateTime(t.year, t.month, t.day - back);
        final key = dateKey(d);
        if (have.contains(key)) continue;
        if (await db.getKv('sleep_dismissed_$key') != null) continue;
        final s = detectSleep(signals: signals, wakeDate: d, now: t);
        if (s != null && sleepHours(s.bed, s.wake) != null) out.add((key, s));
      }
      suggestions = out;
      // Old signals are no longer needed.
      await tracker.clearSignals(DateTime(t.year, t.month, t.day - 4).millisecondsSinceEpoch);
    } catch (_) {
      suggestions = [];
    }
  }

  /// Saves a guess as a real sleep entry. Only runs when the person taps Accept.
  Future<void> acceptSuggestion(String date, {DateTime? bed, DateTime? wake}) async {
    final i = suggestions.indexWhere((e) => e.$1 == date);
    if (i < 0) return;
    final s = suggestions[i].$2;
    await addSleep(bed ?? s.bed, wake ?? s.wake);
    suggestions = [...suggestions]..removeAt(i);
    notifyListeners();
  }

  Future<void> dismissSuggestion(String date) async {
    await db.setKv('sleep_dismissed_$date', '1');
    suggestions = suggestions.where((e) => e.$1 != date).toList();
    notifyListeners();
  }

  /// Set when today's estimated sensor use passes the limit the person chose.
  UsageAlert? usageAlert;
  int usageLimit = defaultUsageLimit;

  Future<void> _refreshUsageAlert() async {
    try {
      final saved = await db.getInt('usage_limit', defaultUsageLimit);
      usageLimit = usageLimits.containsKey(saved) ? saved : defaultUsageLimit;
      final hidden = await db.getKv('usage_alert_hidden') == dateKey(now);
      usageAlert = hidden ? null : usageAlertFor(await loadUsage(), usageLimit);
    } catch (_) {
      usageAlert = null; // the estimate is extra: never block the steps because of it
    }
  }

  Future<void> setUsageLimit(int mah) async {
    await db.setKv('usage_limit', '$mah');
    await db.setKv('usage_alert_hidden', ''); // a new limit starts fresh
    await _refreshUsageAlert();
    notifyListeners();
  }

  /// Hides the alert until tomorrow.
  Future<void> hideUsageAlert() async {
    await db.setKv('usage_alert_hidden', dateKey(now));
    usageAlert = null;
    notifyListeners();
  }

  /// True while a workout is using GPS, so its switch cannot show a wrong state.
  bool gpsRecording = false;
  void setGpsRecording(bool on) {
    if (gpsRecording == on) return;
    gpsRecording = on;
    notifyListeners();
  }

  /// Turns one of the sensors on or off (sleep, screen, motion, light, gps).
  Future<void> setSense(String name, bool on) async {
    await tracker.setSense(name, on);
    sense = {...sense, name: on};
    if ((name == 'sleep' || name == 'screen') && !on) suggestions = [];
    notifyListeners();
  }

  /// Estimated battery use per sensor, from how long each one was switched on.
  Future<UsageSummary> loadUsage() async => summarize(await tracker.readUsage(), now);

  // ---- tracking switch ----------------------------------------------------
  Future<StartResult> setTracking(bool on) async {
    try {
      if (!on) {
        await sync(); // save what was counted so far
        await tracker.stopTracking();
        await _oneAtATime(db.clearLastSnapshot);
        trackingOn = false;
        notifyListeners();
        return StartResult.started;
      }
      if (!await tracker.hasStepSensor()) return StartResult.noSensor;
      var act = await tracker.permission('activity');
      if (act != Perm.granted) act = await tracker.requestPermission('activity');
      await _loadPerms();
      if (act == Perm.blocked) {
        notifyListeners();
        return StartResult.permissionBlocked;
      }
      if (act != Perm.granted) {
        notifyListeners();
        return StartResult.permissionDenied;
      }
      if ((perms['notifications'] ?? Perm.granted) != Perm.granted) {
        await tracker.requestPermission('notifications'); // optional
        await _loadPerms();
      }
      // First reading becomes the starting point.
      final r = await tracker.currentReading(now.millisecondsSinceEpoch);
      await _oneAtATime(() async {
        // Readings left from before the switch was off must not become the start.
        await Future.wait([db.clearLastSnapshot(), tracker.clearSnapshots(now.millisecondsSinceEpoch)]);
        if (r != null) {
          await db.applyStepResult(StepLogResult({}, {}, r));
        }
      });
      await tracker.startTracking();
      trackingOn = true;
      notifyListeners();
      return StartResult.started;
    } catch (_) {
      trackingOn = await tracker.isTracking().catchError((_) => false);
      notifyListeners();
      return StartResult.failed;
    }
  }

  // ---- settings -------------------------------------------------------------
  Future<void> completeOnboarding(UserProfile p, int newGoal) async {
    await db.saveProfile(p);
    await db.saveWeight(dateKey(now), p.weightKg);
    await db.setInt('goal', newGoal);
    await db.setKv('onboarded', '1');
    profile = p;
    goal = newGoal;
    onboardingDone = true;
    await _reload();
    notifyListeners();
  }

  Future<void> updateProfile(UserProfile p) async {
    final weightChanged = profile == null || profile!.weightKg != p.weightKg;
    await db.saveProfile(p);
    if (weightChanged) await db.saveWeight(dateKey(now), p.weightKg);
    profile = p;
    await _reload();
    notifyListeners();
  }

  Future<void> setGoal(int g) async {
    goal = g.clamp(1000, 50000);
    await db.setInt('goal', goal);
    notifyListeners();
  }

  Future<void> setThemeMode(String m) async {
    themeMode = m;
    await db.setKv('theme', m);
    notifyListeners();
  }

  Future<void> saveCalibration(double strideCm) async {
    final p = profile;
    if (p == null) return;
    await updateProfile(p.copyWith(strideCmOverride: strideCm));
  }

  Future<void> saveConfidence(Confidence c) async {
    await db.setKv('confidence', c.name);
    await db.setKv('confidence_date', dateKey(now));
    confidence = c;
    confidenceDate = dateKey(now);
    notifyListeners();
  }

  Future<void> addSleep(DateTime bed, DateTime wake) async {
    final h = sleepHours(bed, wake);
    if (h == null) throw ArgumentError('Sleep must be between 1 and 16 hours.');
    await db.saveSleep(SleepRecord(
        dateKey(wake), bed.millisecondsSinceEpoch, wake.millisecondsSinceEpoch));
    await _reload();
    notifyListeners();
  }

  Future<void> addWorkout(WorkoutRecord w) async {
    await db.addWorkout(w);
    await _reload();
    notifyListeners();
  }

  Future<void> deleteWorkout(int id) async {
    await db.deleteWorkout(id);
    await _reload();
    notifyListeners();
  }

  Future<void> exportData() async {
    final csv = await db.exportCsv();
    await tracker.shareFile('nadavara-export-${dateKey(now)}.csv', csv);
  }

  Future<void> eraseAll() async {
    if (trackingOn) await tracker.stopTracking();
    await _oneAtATime(() async {
      await db.eraseAll();
      try {
        await tracker.eraseSensing();
      } catch (_) {
        // nothing to erase on this phone
      }
    });
    suggestions = [];
    usageAlert = null;
    oddDay = null;
    usageLimit = defaultUsageLimit;
    sense = {'sleep': true, 'screen': true, 'motion': false, 'light': false, 'gps': true};
    profile = null;
    goal = 8000;
    onboardingDone = false;
    trackingOn = false;
    themeMode = 'system';
    confidence = null;
    confidenceDate = null;
    steps = {};
    activeSec = {};
    sleep = [];
    workouts = [];
    weights = [];
    notifyListeners();
  }

  Future<void> refreshPermissions() async {
    await _loadPerms();
    notifyListeners();
  }

  // ---- derived numbers for the screens ---------------------------------------
  int get todaySteps => steps[dateKey(now)] ?? 0;
  int get todayActiveMinutes => ((activeSec[dateKey(now)] ?? 0) / 60).round();

  double get todayDistanceKm {
    final p = profile;
    return p == null ? 0 : distanceKm(todaySteps, p);
  }

  double get todayKcal {
    final p = profile;
    if (p == null) return 0;
    // Walking calories from active time; steps outside active time are small.
    final minutes = todayActiveMinutes.toDouble();
    return walkingKcal(weightKg: p.weightKg, minutes: minutes);
  }

  int get streak => currentStreak(steps, goal, now);
  int get bestStreak => longestStreak(steps, goal);
  int? get suggestedGoal => adaptiveGoal(steps, now);

  /// Average steps per day over the last 14 days that have data (today
  /// excluded because it is not finished).
  int get avgSteps14 {
    var total = 0, n = 0;
    for (var i = 1; i <= 14; i++) {
      final v = steps[dateKey(DateTime(now.year, now.month, now.day - i))];
      if (v != null && v > 0) {
        total += v;
        n++;
      }
    }
    if (n == 0) return todaySteps;
    return (total / n).round();
  }

  DailyPlan? get plan {
    final p = profile;
    if (p == null) return null;
    return buildDailyPlan(p, avgDailySteps: avgSteps14, now: now);
  }

  CoachReply ask(String q) {
    final p = profile;
    if (p == null) {
      return const CoachReply('Set up your profile first so I can give answers that fit you.', [],
          understood: false);
    }
    return askCoach(q, p, now: now, avgDailySteps: avgSteps14);
  }

  bool get hasAnyData => steps.values.any((v) => v > 0);

  /// Readiness for today from last night's sleep and yesterday's steps.
  Readiness? get readinessToday {
    final t = now;
    SleepRecord? last;
    for (final s in sleep) {
      if (s.date == dateKey(t)) last = s;
    }
    if (last == null) return null;
    final yKey = dateKey(DateTime(t.year, t.month, t.day - 1));
    final yesterday = steps[yKey] ?? 0;
    var total = 0, n = 0;
    for (var i = 1; i <= 28; i++) {
      final v = steps[dateKey(DateTime(t.year, t.month, t.day - i))];
      if (v != null && v > 0) {
        total += v;
        n++;
      }
    }
    final avg = n == 0 ? 0.0 : total / n;
    return readiness(sleepHours: last.hours, yesterdaySteps: yesterday, avg28Steps: avg);
  }
}
