/// The app's single source of truth. Screens read from here and call its
/// methods; it talks to the database and the Android bridge.
library;

import 'package:flutter/foundation.dart';

import '../domain/coach.dart';
import '../domain/health.dart';
import '../domain/insights.dart';
import '../domain/profile.dart';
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
  Future<void> sync() async {
    try {
      final snaps = await tracker.readSnapshots();
      if (snaps.isNotEmpty) {
        final prev = await db.lastSnapshot();
        final result = processSnapshots(snaps, prev);
        await db.applyStepResult(result);
        final last = result.last;
        if (last != null) await tracker.clearSnapshots(last.tMs);
      }
      final on = await tracker.isTracking();
      if (!on && trackingOn) {
        // Switched off from the notification: next start is a fresh baseline.
        await db.clearLastSnapshot();
      }
      trackingOn = on;
      await _reload();
      loadError = null;
    } catch (e) {
      loadError = 'We could not update your steps. ${e is TrackerError ? e.message : ''}'.trim();
    }
    notifyListeners();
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

  // ---- tracking switch ----------------------------------------------------
  Future<StartResult> setTracking(bool on) async {
    try {
      if (!on) {
        await sync(); // save what was counted so far
        await tracker.stopTracking();
        await db.clearLastSnapshot();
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
      final c = await tracker.currentCounter();
      await db.clearLastSnapshot();
      if (c != null) {
        await db.applyStepResult(StepLogResult({}, {}, Snapshot(now.millisecondsSinceEpoch, c)));
      }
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
    await db.eraseAll();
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
