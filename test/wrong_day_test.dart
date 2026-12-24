import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nadavara/data/controller.dart';
import 'package:nadavara/data/db.dart';
import 'package:nadavara/domain/profile.dart';
import 'package:nadavara/domain/step_log.dart';
import 'package:nadavara/platform/tracker.dart';
import 'package:nadavara/ui/today.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

int ms(int d, int h, [int m = 0]) => DateTime(2026, 12, d, h, m).millisecondsSinceEpoch;

Snapshot on7(int t, int c) => Snapshot(t, c, 7, 500 * 3600000 + t - ms(24, 0));
Snapshot on8(int t, int c) => Snapshot(t, c, 8, t - ms(24, 6, 40));

void main() {
  sqfliteFfiInit();
  late AppDb db;
  late FakeTracker tr;
  late AppController c;
  setUp(() async {
    db = await AppDb.open(inMemoryDatabasePath, factory: databaseFactoryFfi);
    tr = FakeTracker();
    c = AppController(db, tr, clock: () => DateTime(2026, 12, 24, 9));
    await c.init();
    await c.completeOnboarding(
        UserProfile(name: 'S', sex: Sex.male, birthDate: DateTime(1996, 6, 15), heightCm: 170, weightKg: 70,
            goal: Goal.maintain, dietPref: DietPref.veg), 8000);
    await db.applyStepResult(StepLogResult(
        {'2026-12-21': 6000, '2026-12-22': 70000, '2026-12-23': 155832},
        {'2026-12-22': 6 * 3600, '2026-12-23': 60}, null));
    await c.sync();
  });
  tearDown(() => db.close());

  test('only the impossible day is found; a real very long walk is left alone', () => expect(c.oddDay, '2026-12-23'));

  test('correcting it changes that day only, and new steps still add up', () async {
    await c.correctDay('2026-12-23', 5200);
    expect(c.steps, {'2026-12-21': 6000, '2026-12-22': 70000, '2026-12-23': 5200});
    expect(c.oddDay, isNull);
    expect(() => c.correctDay('2026-12-23', -1), throwsArgumentError);
    expect(() => c.correctDay('2026-12-23', 100001), throwsArgumentError);
  });

  test('steps still waiting are not added on top of a corrected day', () async {
    await db.clearLastSnapshot();
    tr.snaps = [Snapshot(ms(23, 20), 500), Snapshot(ms(23, 21), 900)];
    await c.correctDay('2026-12-23', 5200);
    expect(c.steps['2026-12-23'], 5200);
  });

  test('switching on starts fresh, whatever was left from before', () async {
    tr.counter = null; // the phone does not answer in time
    tr.snaps = [Snapshot(ms(24, 1), 1000)];
    await c.setTracking(true);
    expect(tr.snaps, isEmpty);
    expect(await db.stepAllowance(), 0);
    tr.snaps = [on7(ms(24, 9, 1), 4000), on7(ms(24, 9, 2), 4010)];
    await c.sync();
    expect(c.todaySteps, 10);
  });

  test('keeping it is remembered', () async {
    await c.keepDay('2026-12-23');
    await c.sync();
    expect(c.oddDay, isNull);
    expect(c.steps['2026-12-23'], 155832);
  });

  test('whole path: hiccups on a phone that was on for weeks', () async {
    tr.counter = 155700;
    await c.setTracking(true);
    await db.clearLastSnapshot();
    for (final s in [
      on7(ms(24, 6), 155700), on7(ms(24, 6, 1), 155698), on7(ms(24, 6, 2), 0),
      on7(ms(24, 6, 20), 156700), on8(ms(24, 7), 200), // real restart
      on8(ms(24, 7, 30), 900),
    ]) {
      tr.snaps = [...tr.snaps, s];
      await c.sync();
      expect(tr.snaps, isEmpty); // handled readings are removed, used or not
    }
    expect(c.todaySteps, 1000 + 200 + 700);
    final report = await db.stepTrace();
    expect(report, matches(RegExp(r'155698,7,\d+,lower')));
    expect(report, contains('phone restarted'));
  });

  test('a last reading saved by an older version still works', () async {
    await db.setKv('last_snap', '${ms(24, 5)},155700');
    expect(await db.lastSnapshot(), Snapshot(ms(24, 5), 155700));
    tr.snaps = [on7(ms(24, 6), 155690), on7(ms(24, 7), 155950)];
    await c.sync();
    expect(c.todaySteps, 250);
    expect((await db.lastSnapshot())!.boot, 7);
  });

  test('the step report stays small and is shared only on request', () async {
    await db.applyStepResult(StepLogResult({}, {}, null, 0, null, 0, [for (var i = 0; i < 900; i++) 'line $i']));
    final lines = (await db.stepTrace()).split('\n');
    expect(lines.length, AppDb.maxTrace);
    expect(lines.last, 'line 899');
    await c.shareStepReport();
    await c.eraseAll();
    expect(await db.stepTrace(), isEmpty);
  });

  testWidgets('Today shows the card; a wrong entry is explained; saving fixes it', (t) async {
    t.view.physicalSize = const Size(780, 5000);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    Future<void> wait() async {
      for (var i = 0; i < 12; i++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 25)));
        await t.pump(const Duration(milliseconds: 60));
      }
    }

    await t.pumpWidget(MaterialApp(home: ListenableBuilder(listenable: c, builder: (_, _) => TodayScreen(c: c))));
    await wait();
    expect(find.textContaining('155,832 steps is not possible'), findsOneWidget);
    await t.tap(find.text('Correct it'));
    await wait();
    await t.tap(find.text('Save steps'));
    await wait();
    expect(find.text('Enter a number from 0 to 100,000.'), findsOneWidget);
    await t.enterText(find.byType(TextField), '5,200');
    await t.tap(find.text('Save steps'));
    await wait();
    expect(c.steps['2026-12-23'], 5200);
    expect(find.text('Correct it'), findsNothing);
  });
}
