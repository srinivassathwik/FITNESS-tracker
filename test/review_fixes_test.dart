// One test for each problem found by the independent review of version 1.1.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nadavara/data/controller.dart';
import 'package:nadavara/data/db.dart';
import 'package:nadavara/domain/coach.dart';
import 'package:nadavara/domain/profile.dart';
import 'package:nadavara/domain/sleep_detect.dart';
import 'package:nadavara/domain/step_log.dart';
import 'package:nadavara/platform/tracker.dart';
import 'package:nadavara/ui/sensors_screen.dart';
import 'package:nadavara/ui/workout_screen.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

int ms(int d, int h, [int m = 0, int s = 0]) => DateTime(2026, 12, d, h, m, s).millisecondsSinceEpoch;

final _p = UserProfile(
    name: 't', sex: Sex.male, birthDate: DateTime(1996, 6, 15),
    heightCm: 170, weightKg: 70, goal: Goal.maintain, dietPref: DietPref.veg);

CoachReply ask(String q) => askCoach(q, _p, now: DateTime(2026, 12, 21), avgDailySteps: 6000);

SleepSuggestion? night(List<String> lines, DateTime now, {DateTime? wake}) => detectSleep(
    signals: parseSignals(lines, nowMs: now.millisecondsSinceEpoch), wakeDate: wake ?? DateTime(2026, 12, 21), now: now);

void main() {
  sqfliteFfiInit();

  test('1. warning signs always lead to medical help, whoever it is about', () {
    for (final q in [
      'I am pregnant and have chest pain', 'my child has chest pain', 'elderly father feels dizzy and faint',
      'chest pain while walking', 'I get breathless and dizzy, how many calories should I eat', 'knee pain after steps',
    ]) {
      expect(ask(q).text, contains('get medical help right away'), reason: q);
    }
    expect(ask('best chest exercise').text, isNot(contains('get medical help right away')));
  });

  test('2. an evening rest is never filed under the next day', () {
    final lines = [
      '${ms(20, 17)},S,0', '${ms(20, 17, 30)},1', '${ms(20, 18, 30)},0', // quiet 18:30-22:00
      '${ms(20, 22)},1', '${ms(20, 22, 30)},0', '${ms(21, 0, 40)},1',
    ];
    expect(night(lines, DateTime(2026, 12, 21, 0, 45)), isNull);
  });

  test('4a. hours with the screen signal off are never called sleep', () {
    final lines = [
      '${ms(20, 18)},S,0', '${ms(20, 18)},1', '${ms(20, 22)},E', // switched off at 22:00
      '${ms(21, 8)},S,0', '${ms(21, 8)},1',
    ];
    expect(night(lines, DateTime(2026, 12, 21, 9)), isNull);
  });

  test('4b. switching the screen signal off and on the same evening keeps the night', () {
    final lines = [
      '${ms(20, 18)},S,0', '${ms(20, 18)},1', '${ms(20, 19)},E', '${ms(20, 20)},S,0', '${ms(20, 20)},1',
      '${ms(20, 20, 5)},0', '${ms(20, 22)},1', '${ms(20, 23)},0', '${ms(21, 7)},1', '${ms(21, 7, 10)},0',
    ];
    final s = night(lines, DateTime(2026, 12, 21, 9))!;
    expect(s.bed, DateTime(2026, 12, 20, 23));
    expect(s.wake, DateTime(2026, 12, 21, 7));
  });

  test('5. the card is ready even when the app is opened seconds after waking', () {
    final lines = ['${ms(20, 18)},S,0', '${ms(20, 22)},1', '${ms(20, 23)},0', '${ms(21, 7)},1'];
    final s = night(lines, DateTime(2026, 12, 21, 7, 0, 20))!;
    expect(s.wake, DateTime(2026, 12, 21, 7));
  });

  test('6. one lights-off reading before bed counts for the whole night', () {
    final base = ['${ms(20, 18)},S,0', '${ms(20, 22)},1', '${ms(20, 23)},0', '${ms(21, 7)},1', '${ms(21, 7, 5)},0'];
    final now = DateTime(2026, 12, 21, 8);
    expect(night([...base, '${ms(20, 21)},L,120', '${ms(20, 22, 58)},L,1'], now)!.darkRoom, isTrue);
    expect(night([...base, '${ms(20, 22, 58)},L,1', '${ms(20, 23, 30)},L,90'], now)!.darkRoom, isFalse);
    expect(night([...base, '${ms(20, 10)},L,1'], now)!.darkRoom, isNull); // far too old
  });

  test('10. food values do not hijack other questions', () {
    expect(ask('calories to lose weight without rice').text, isNot(contains('per 100 g')));
    final kids = ask('how much sleep do kids need');
    expect(kids.understood, isFalse);
    expect(kids.text, contains('doctor'));
    expect(ask('calories in rice').text, contains('per 100 g'));
  });

  group('with a controller', () {
    late AppDb db;
    late FakeTracker tr;
    late AppController c;
    setUp(() async {
      db = await AppDb.open(inMemoryDatabasePath, factory: databaseFactoryFfi);
      tr = FakeTracker();
      c = AppController(db, tr, clock: () => DateTime(2026, 12, 21, 12));
      await c.init();
      await c.completeOnboarding(_p, 8000);
      await c.setTracking(true);
    });
    tearDown(() => db.close());

    test('3. after delete all, no old step reading can come back', () async {
      tr.snaps = [Snapshot(ms(21, 9), 1000), Snapshot(ms(21, 10), 1300)];
      await c.setSense('motion', true);
      await c.eraseAll();
      await c.sync();
      expect(tr.snaps, isEmpty);
      expect(c.todaySteps, 0);
      expect(c.sense['motion'], isFalse);
    });

    Future<void> show(WidgetTester t, Widget Function() w) async {
      t.view.physicalSize = const Size(780, 8000);
      t.view.devicePixelRatio = 2;
      addTearDown(t.view.reset);
      await t.pumpWidget(MaterialApp(home: ListenableBuilder(listenable: c, builder: (_, _) => w())));
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
      await t.pump(const Duration(milliseconds: 300));
    }

    Future<void> wait(WidgetTester t) async {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
      await t.pump();
    }

    testWidgets('7. GPS off and no step counter: says only time is recorded', (t) async {
      tr.counter = null;
      await c.setSense('gps', false);
      await show(t, () => WorkoutScreen(c: c));
      await t.tap(find.text('Start'));
      await wait(t);
      expect(tr.perms['activity'], Perm.granted); // it asked
      expect(find.textContaining('only time is recorded'), findsOneWidget);
      await t.tap(find.text('Finish'));
      await wait(t);
    });

    testWidgets('8. double tap on Start leaves no timer running after Finish', (t) async {
      await c.setSense('gps', false);
      await show(t, () => WorkoutScreen(c: c));
      await t.tap(find.text('Start'));
      await t.tap(find.text('Start'), warnIfMissed: false);
      await wait(t);
      await t.tap(find.text('Finish'));
      await wait(t);
      // The test framework fails here by itself if a timer is still pending.
      expect(find.text('Start'), findsOneWidget);
    });

    testWidgets('9. the GPS switch is locked while a workout is recording', (t) async {
      await show(t, () => WorkoutScreen(c: c));
      await t.tap(find.text('Start'));
      await wait(t);
      expect(c.gpsRecording, isTrue);
      await t.tap(find.text('Finish'));
      await wait(t);
      expect(c.gpsRecording, isFalse);
      c.setGpsRecording(true);
      await show(t, () => SensorsScreen(c: c));
      expect(find.textContaining('Recording a workout now'), findsOneWidget);
      final card = find.ancestor(of: find.textContaining('Recording a workout now'), matching: find.byType(Column)).last;
      expect(card, findsOneWidget);
      expect(t.widgetList<Switch>(find.byType(Switch)).last.onChanged, isNull);
    });
  });
}
