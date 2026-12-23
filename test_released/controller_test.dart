import 'package:flutter_test/flutter_test.dart';
import 'package:nadavara/data/controller.dart';
import 'package:nadavara/data/db.dart';
import 'package:nadavara/domain/profile.dart';
import 'package:nadavara/domain/step_log.dart';
import 'package:nadavara/platform/tracker.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

int ms(int d, int h, [int m = 0]) => DateTime(2026, 12, d, h, m).millisecondsSinceEpoch;

UserProfile prof() => UserProfile(
    name: 'Surya', sex: Sex.male, birthDate: DateTime(1996, 6, 15),
    heightCm: 170, weightKg: 70, goal: Goal.maintain, dietPref: DietPref.veg);

void main() {
  sqfliteFfiInit();
  late AppDb db;
  late FakeTracker tr;
  late AppController c;
  var clock = DateTime(2026, 12, 21, 12);

  setUp(() async {
    db = await AppDb.open(inMemoryDatabasePath, factory: databaseFactoryFfi);
    tr = FakeTracker();
    clock = DateTime(2026, 12, 21, 12);
    c = AppController(db, tr, clock: () => clock);
  });
  tearDown(() => db.close());

  test('fresh install: loads with no data and no profile', () async {
    await c.init();
    expect(c.loading, isFalse);
    expect(c.loadError, isNull);
    expect(c.profile, isNull);
    expect(c.onboardingDone, isFalse);
    expect(c.todaySteps, 0);
    expect(c.hasAnyData, isFalse);
    expect(c.plan, isNull);
  });

  test('onboarding saves profile, goal and first weight', () async {
    await c.init();
    await c.completeOnboarding(prof(), 9000);
    expect(c.onboardingDone, isTrue);
    expect(c.goal, 9000);
    expect(c.weights.single.value, 70);
    // a new controller on the same database sees it
    final c2 = AppController(db, tr, clock: () => clock);
    await c2.init();
    expect(c2.onboardingDone, isTrue);
    expect(c2.profile!.name, 'Surya');
    expect(c2.goal, 9000);
  });

  test('turning on: permission denied, blocked, no sensor', () async {
    await c.init();
    tr.nextRequestResult = Perm.denied;
    expect(await c.setTracking(true), StartResult.permissionDenied);
    expect(c.trackingOn, isFalse);
    tr.perms['activity'] = Perm.blocked;
    tr.nextRequestResult = Perm.blocked; // Android answers 'blocked' without a dialog
    expect(await c.setTracking(true), StartResult.permissionBlocked);
    tr.stepSensor = false;
    expect(await c.setTracking(true), StartResult.noSensor);
  });

  test('turning on works and records the starting point', () async {
    await c.init();
    tr.counter = 5000;
    expect(await c.setTracking(true), StartResult.started);
    expect(c.trackingOn, isTrue);
    expect(tr.tracking, isTrue);
    expect((await db.lastSnapshot())!.counter, 5000);
  });

  test('start failure is reported, not thrown', () async {
    await c.init();
    tr.failStart = true;
    expect(await c.setTracking(true), StartResult.failed);
    expect(c.trackingOn, isFalse);
  });

  test('steps flow from snapshots to the screen number', () async {
    await c.init();
    tr.counter = 1000;
    await c.setTracking(true);
    tr.snaps = [
      Snapshot(ms(21, 9), 1000 + 0),
      Snapshot(ms(21, 10), 2500),
      Snapshot(ms(21, 11), 4200),
    ];
    await c.sync();
    // baseline was saved at "now" (12:00 clock) so older snapshots are ignored;
    // use snapshots after the baseline instead:
    clock = DateTime(2026, 12, 21, 18);
    final base = (await db.lastSnapshot())!;
    tr.snaps = [
      Snapshot(base.tMs + 3600000, base.counter + 700),
      Snapshot(base.tMs + 7200000, base.counter + 1800),
    ];
    await c.sync();
    expect(c.todaySteps, 1800);
    expect(tr.snaps, isEmpty, reason: 'processed snapshots are cleared');
    // syncing again changes nothing
    await c.sync();
    expect(c.todaySteps, 1800);
  });

  test('steps taken while switched off are not counted', () async {
    await c.init();
    tr.counter = 1000;
    await c.setTracking(true);
    final base = (await db.lastSnapshot())!;
    tr.snaps = [Snapshot(base.tMs + 60000, base.counter + 100)];
    await c.sync();
    expect(c.todaySteps, 100);
    await c.setTracking(false);
    expect(c.trackingOn, isFalse);
    // user walks 5000 steps with tracking off, then turns it on again
    clock = DateTime(2026, 12, 21, 15);
    tr.counter = base.counter + 5100;
    await c.setTracking(true);
    tr.snaps = [Snapshot(clock.millisecondsSinceEpoch + 60000, base.counter + 5160)];
    await c.sync();
    expect(c.todaySteps, 160, reason: '100 before + 60 after, not +5000');
  });

  test('switch turned off from the notification is noticed', () async {
    await c.init();
    await c.setTracking(true);
    tr.tracking = false; // notification button
    await c.sync();
    expect(c.trackingOn, isFalse);
    expect(await db.lastSnapshot(), isNull);
  });

  test('errors become a message and keep the app alive', () async {
    final bad = _BrokenTracker();
    final c3 = AppController(db, bad, clock: () => clock);
    await c3.init();
    expect(c3.loading, isFalse);
    expect(c3.loadError, isNotNull);
  });

  test('derived numbers', () async {
    await c.init();
    await c.completeOnboarding(prof(), 5000);
    await db.applyStepResult(StepLogResult({
      '2026-12-21': 6000,
      '2026-12-20': 5500,
      '2026-12-19': 4000,
      '2026-12-18': 7000,
    }, {'2026-12-21': 1800}, null));
    await c.sync();
    expect(c.todaySteps, 6000);
    expect(c.todayActiveMinutes, 30);
    expect(c.streak, 2);
    expect(c.todayDistanceKm, closeTo(6000 * 70.55 / 100000, 0.01));
    expect(c.todayKcal, closeTo(3.5 * 70 * 0.5, 0.01));
    expect(c.avgSteps14, ((5500 + 4000 + 7000) / 3).round());
    expect(c.plan, isNotNull);
  });

  test('sleep rules and readiness', () async {
    await c.init();
    await c.completeOnboarding(prof(), 8000);
    expect(readinessNull(c), isTrue);
    await c.addSleep(DateTime(2026, 12, 20, 23), DateTime(2026, 12, 21, 6, 30));
    expect(c.readinessToday, isNotNull);
    expect(() => c.addSleep(DateTime(2026, 12, 21, 6), DateTime(2026, 12, 21, 6, 20)),
        throwsArgumentError);
  });

  test('export and erase', () async {
    await c.init();
    await c.completeOnboarding(prof(), 8000);
    await c.exportData();
    expect(tr.shared, contains('nadavara-export-2026-12-21.csv'));
    await c.eraseAll();
    expect(c.profile, isNull);
    expect(await db.loadProfile(), isNull);
  });

  test('ask without profile', () async {
    await c.init();
    expect(c.ask('how many calories').understood, isFalse);
  });

  test('theme and goal limits', () async {
    await c.init();
    await c.setThemeMode('dark');
    expect(c.themeMode, 'dark');
    await c.setGoal(10);
    expect(c.goal, 1000);
    await c.setGoal(999999);
    expect(c.goal, 50000);
    await db.setKv('theme', 'garbage');
    final c2 = AppController(db, tr, clock: () => clock);
    await c2.init();
    expect(c2.themeMode, 'system');
  });
}

bool readinessNull(AppController c) => c.readinessToday == null;

class _BrokenTracker extends FakeTracker {
  @override
  Future<bool> hasStepSensor() async => throw TrackerError('x', 'Sensor unavailable.');
}
