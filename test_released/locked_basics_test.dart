import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nadavara/data/controller.dart';
import 'package:nadavara/data/db.dart';
import 'package:nadavara/domain/insights.dart';
import 'package:nadavara/domain/profile.dart';
import 'package:nadavara/platform/tracker.dart';
import 'package:nadavara/ui/settings_screen.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Basics people rely on since version 1.0 that no other test was watching.
void main() {
  sqfliteFfiInit();
  late AppDb db;
  late AppController c;
  AppController fresh() => AppController(db, FakeTracker(), clock: () => DateTime(2026, 12, 21, 12));
  setUp(() async {
    db = await AppDb.open(inMemoryDatabasePath, factory: databaseFactoryFfi);
    c = fresh();
    await c.init();
  });
  tearDown(() => db.close());

  test('a new user starts with a goal of 8,000 steps', () => expect(c.goal, 8000));

  test('goal, look and profile are remembered after closing the app', () async {
    await c.setGoal(9500);
    await c.setThemeMode('dark');
    await c.updateProfile(UserProfile(
        name: 'Surya', sex: Sex.male, birthDate: DateTime(1996, 6, 15), heightCm: 170, weightKg: 70,
        goal: Goal.maintain, dietPref: DietPref.veg));
    final again = fresh();
    await again.init();
    expect(again.goal, 9500);
    expect(again.themeMode, 'dark');
    expect(again.profile!.name, 'Surya');
    expect(again.profile!.weightKg, 70);
  });

  test('deleting a workout removes only that one, for good', () async {
    for (final h in [7, 18]) {
      final s = DateTime(2026, 12, 20, h).millisecondsSinceEpoch;
      await c.addWorkout(WorkoutRecord(
          startMs: s, endMs: s + 1800000, type: 'walk', distanceM: h * 100, steps: 2000, kcal: 100, route: const []));
    }
    await c.deleteWorkout(c.workouts.firstWhere((w) => w.distanceM == 700).id!);
    final again = fresh();
    await again.init();
    expect(again.workouts.single.distanceM, 1800);
  });

  test('reaching the goal exactly counts for the streak', () {
    final days = {'2026-12-19': 8000, '2026-12-20': 8000, '2026-12-21': 8000};
    expect(currentStreak(days, 8000, DateTime(2026, 12, 21)), 3);
    expect(currentStreak(days, 8001, DateTime(2026, 12, 21)), 0);
  });

  test('readiness levels change at 75 and 50', () {
    Readiness r(double h, int steps) => readiness(sleepHours: h, yesterdaySteps: steps, avg28Steps: 6000);
    expect((r(4.1, 6000).score, r(4.1, 6000).level), (75, ReadinessLevel.good));
    expect((r(4.0, 6000).score, r(4.0, 6000).level), (74, ReadinessLevel.easy));
    expect((r(3.5, 9000).score, r(3.5, 9000).level), (50, ReadinessLevel.easy));
    expect((r(3.4, 9000).score, r(3.4, 9000).level), (49, ReadinessLevel.rest));
  });

  testWidgets('the look buttons set Auto, Light and Dark', (t) async {
    t.view.physicalSize = const Size(780, 8000);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(
        home: ListenableBuilder(listenable: c, builder: (_, _) => SettingsScreen(c: c))));
    await t.pump(const Duration(milliseconds: 300));
    for (final (label, mode) in [('Dark', 'dark'), ('Light', 'light'), ('Auto', 'system')]) {
      await t.tap(find.text(label));
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
      await t.pump(const Duration(milliseconds: 300));
      expect(c.themeMode, mode);
    }
  });
}
