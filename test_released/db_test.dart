import 'package:flutter_test/flutter_test.dart';
import 'package:nadavara/data/db.dart';
import 'package:nadavara/domain/profile.dart';
import 'package:nadavara/domain/step_log.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  late AppDb db;

  setUp(() async {
    db = await AppDb.open(inMemoryDatabasePath, factory: databaseFactoryFfi);
  });
  tearDown(() => db.close());

  UserProfile prof() => UserProfile(
      name: 'Surya', sex: Sex.male, birthDate: DateTime(1996, 6, 15),
      heightCm: 170, weightKg: 70, goal: Goal.lose, dietPref: DietPref.veg);

  test('profile round trip and missing profile', () async {
    expect(await db.loadProfile(), isNull);
    await db.saveProfile(prof());
    final p = await db.loadProfile();
    expect(p!.name, 'Surya');
    expect(p.goal, Goal.lose);
  });

  test('damaged profile text does not crash', () async {
    await db.setKv('profile', '{not json');
    expect(await db.loadProfile(), isNull);
  });

  test('steps accumulate, snapshot saved with them', () async {
    final r1 = StepLogResult({'2026-12-21': 500}, {'2026-12-21': 60}, const Snapshot(10, 99));
    await db.applyStepResult(r1);
    await db.applyStepResult(StepLogResult({'2026-12-21': 250, '2026-12-22': 10}, {}, const Snapshot(20, 120)));
    final m = await db.stepsBetween('2026-12-01', '2026-12-31');
    expect(m['2026-12-21'], 750);
    expect(m['2026-12-22'], 10);
    expect((await db.activeSecBetween('2026-12-01', '2026-12-31'))['2026-12-21'], 60);
    expect(await db.lastSnapshot(), const Snapshot(20, 120));
    expect(await db.totalDaysWithData(), 2);
  });

  test('range query excludes outside days', () async {
    await db.applyStepResult(StepLogResult({'2026-11-30': 1, '2026-12-01': 2, '2026-12-31': 3, '2027-01-01': 4}, {}, null));
    final m = await db.stepsBetween('2026-12-01', '2026-12-31');
    expect(m.keys.toSet(), {'2026-12-01', '2026-12-31'});
  });

  test('workouts save, list newest first, delete', () async {
    for (final t in [1000, 3000, 2000]) {
      await db.addWorkout(WorkoutRecord(
          startMs: t, endMs: t + 600000, type: 'walk', distanceM: 1234.5,
          steps: 1500, kcal: 55.5, route: [[17.1, 78.2], [17.2, 78.3]]));
    }
    final list = await db.workouts();
    expect(list.map((w) => w.startMs), [3000, 2000, 1000]);
    expect(list.first.route.first, [17.1, 78.2]);
    expect(list.first.durationS, 600);
    await db.deleteWorkout(list.first.id!);
    expect((await db.workouts()).length, 2);
  });

  test('sleep replace on same date', () async {
    await db.saveSleep(const SleepRecord('2026-12-21', 0, 7 * 3600000));
    await db.saveSleep(const SleepRecord('2026-12-21', 0, 8 * 3600000));
    final l = await db.sleepBetween('2026-12-01', '2026-12-31');
    expect(l.length, 1);
    expect(l.first.hours, 8.0);
  });

  test('export contains everything and erase removes everything', () async {
    await db.saveProfile(prof());
    await db.applyStepResult(StepLogResult({'2026-12-21': 4321}, {'2026-12-21': 600}, null));
    await db.saveWeight('2026-12-21', 70.5);
    final csv = await db.exportCsv();
    expect(csv, contains('day,2026-12-21,4321,10'));
    expect(csv, contains('weight,2026-12-21,70.5'));
    await db.eraseAll();
    expect(await db.loadProfile(), isNull);
    expect((await db.stepsBetween('0000', '9999')), isEmpty);
    expect(await db.lastSnapshot(), isNull);
  });
}
