import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nadavara/data/controller.dart';
import 'package:nadavara/data/db.dart';
import 'package:nadavara/domain/profile.dart';
import 'package:nadavara/domain/sensor_usage.dart';
import 'package:nadavara/platform/tracker.dart';
import 'package:nadavara/ui/sensors_screen.dart';
import 'package:nadavara/ui/sleep_screen.dart';
import 'package:nadavara/ui/widgets.dart';
import 'package:nadavara/ui/workout_screen.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

int ms(int d, int h, [int m = 0]) => DateTime(2026, 12, d, h, m).millisecondsSinceEpoch;

UserProfile prof() => UserProfile(
    name: 'Surya', sex: Sex.male, birthDate: DateTime(1996, 6, 15),
    heightCm: 170, weightKg: 70, goal: Goal.maintain, dietPref: DietPref.veg);

/// A normal night: awake with the phone until 23:00, asleep, up at 06:30 on the 21st.
List<String> night() => [
      '${ms(20, 18)},S,0',
      '${ms(20, 22)},1',
      '${ms(20, 23)},0',
      '${ms(21, 6, 30)},1',
      '${ms(21, 6, 45)},0',
    ];

void main() {
  sqfliteFfiInit();
  late AppDb db;
  late FakeTracker tr;
  late AppController c;

  setUp(() async {
    db = await AppDb.open(inMemoryDatabasePath, factory: databaseFactoryFfi);
    tr = FakeTracker()..signals = night();
    c = AppController(db, tr, clock: () => DateTime(2026, 12, 21, 12));
    await c.init();
    await c.completeOnboarding(prof(), 8000);
    await c.setTracking(true);
    await c.sync();
  });
  tearDown(() => db.close());

  group('suggestions', () {
    test('a suggestion appears for last night but nothing is saved by itself', () async {
      expect(c.suggestions.length, 1);
      expect(c.suggestions.first.$1, '2026-12-21');
      expect(c.sleep, isEmpty);
    });

    test('accepting saves one night and removes the card', () async {
      await c.acceptSuggestion('2026-12-21');
      expect(c.sleep.length, 1);
      expect(c.sleep.first.hours, greaterThan(6));
      expect(c.suggestions, isEmpty);
      await c.sync();
      expect(c.suggestions, isEmpty); // not offered again once saved
    });

    test('dismissing hides it for good, even after a sync', () async {
      await c.dismissSuggestion('2026-12-21');
      expect(c.suggestions, isEmpty);
      await c.sync();
      expect(c.suggestions, isEmpty);
      expect(c.sleep, isEmpty);
    });

    test('switching sleep detection off clears suggestions and none come back', () async {
      await c.setSense('sleep', false);
      expect(c.suggestions, isEmpty);
      expect(tr.sense['sleep'], isFalse);
      await c.sync();
      expect(c.suggestions, isEmpty);
    });

    test('no signals means no suggestion', () async {
      tr.signals = [];
      await c.sync();
      expect(c.suggestions, isEmpty);
    });

    test('garbage signals do not crash', () async {
      tr.signals = ['x', ',,,', 'abc,def', '12'];
      await c.sync();
      expect(c.suggestions, isEmpty);
    });
  });

  group('switches', () {
    test('each switch reaches the phone and is remembered', () async {
      await c.setSense('motion', true);
      await c.setSense('light', true);
      expect(tr.sense['motion'], isTrue);
      expect(c.sense['light'], isTrue);
      await c.setSense('motion', false);
      expect(c.sense['motion'], isFalse);
      expect(tr.sense['light'], isTrue); // the other one is untouched
    });
  });

  group('erase', () {
    test('delete all my data also wipes signals and suggestions', () async {
      await c.eraseAll();
      expect(tr.signals, isEmpty);
      expect(c.suggestions, isEmpty);
    });
  });

  group('screens', () {
    Future<void> show(WidgetTester t, Widget w) async {
      t.view.physicalSize = const Size(780, 8000);
      t.view.devicePixelRatio = 2;
      addTearDown(() {
        t.view.resetPhysicalSize();
        t.view.resetDevicePixelRatio();
      });
      await t.pumpWidget(MaterialApp(home: w));
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await t.pump(const Duration(milliseconds: 600));
    }

    testWidgets('sleep screen shows the suggestion with three choices', (t) async {
      await show(t, ListenableBuilder(listenable: c, builder: (_, _) => SleepScreen(c: c)));
      expect(find.text('Looks like you slept'), findsOneWidget);
      expect(find.text('Save this'), findsOneWidget);
      expect(find.text('Change'), findsOneWidget);
      expect(find.text('Not right'), findsOneWidget);
    });

    testWidgets('tapping Save this saves the night', (t) async {
      await show(t, ListenableBuilder(listenable: c, builder: (_, _) => SleepScreen(c: c)));
      await t.tap(find.text('Save this'));
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
      await t.pump(const Duration(milliseconds: 600));
      expect(c.sleep.length, 1);
      expect(find.text('Looks like you slept'), findsNothing);
    });

    testWidgets('sensors screen lists every sensor with its job', (t) async {
      tr.usage = UsageRaw(
        msByDay: {'steps': {dayKeyOf(DateTime(2026, 12, 21)): 4 * 3600000}},
        powerMa: const {'steps': 0.15, 'motion': 0.3, 'light': 0.1},
        present: const {'steps': true, 'motion': true, 'light': true, 'screen': true, 'gps': true},
      );
      await show(t, SensorsScreen(c: c));
      for (final n in sensorNames) {
        // exactly one card for this sensor, holding its job text and one switch
        final card = find.ancestor(of: find.text(sensorRole[n]!.$1), matching: find.byType(AppCard));
        expect(card, findsOneWidget, reason: n);
        expect(find.descendant(of: card, matching: find.text(sensorLabels[n]!)), findsOneWidget, reason: n);
        expect(find.descendant(of: card, matching: find.byType(Switch)), findsOneWidget, reason: n);
      }
      expect(find.text('Counts your steps and walking time'), findsOneWidget);
      expect(find.text('Notes whether the room was dark while you slept'), findsOneWidget);
      expect(find.textContaining('estimates'), findsOneWidget);
    });

    testWidgets('a sensor switch changes the setting', (t) async {
      tr.usage = const UsageRaw(present: {'steps': true, 'motion': true, 'light': true, 'screen': true, 'gps': true});
      await show(t, SensorsScreen(c: c));
      expect(c.sense['motion'], isFalse);
      final motion = find.ancestor(of: find.text('Motion'), matching: find.byType(AppCard)).first;
      await t.tap(find.descendant(of: motion, matching: find.byType(Switch)));
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
      await t.pump(const Duration(milliseconds: 600));
      expect(c.sense['motion'], isTrue);
    });

    testWidgets('the ranking chart puts the hungriest sensor first', (t) async {
      final day = dayKeyOf(DateTime(2026, 12, 21));
      tr.usage = UsageRaw(
        msByDay: {'steps': {day: 10 * 3600000}, 'gps': {day: 3600000}, 'motion': {day: 8 * 3600000}},
        powerMa: const {'steps': 0.1, 'motion': 0.25},
        present: const {'steps': true, 'motion': true, 'light': false, 'screen': true, 'gps': true},
      );
      await show(t, SensorsScreen(c: c));
      final bars = t.widgetList<LinearProgressIndicator>(find.byType(LinearProgressIndicator)).toList();
      expect(bars.length, 4); // the missing light sensor is left out
      expect(bars.first.value, 1.0);
      expect(find.text('30.0 mAh'), findsOneWidget);
      double y(String s) => t.getTopLeft(find.text(s).first).dy;
      expect(y('GPS (workouts)'), lessThan(y('Motion')));
      expect(y('Motion'), lessThan(y('Step counter')));
    });

    testWidgets('GPS has its own switch', (t) async {
      tr.usage = const UsageRaw(present: {'steps': true, 'motion': true, 'light': true, 'screen': true, 'gps': true});
      await show(t, SensorsScreen(c: c));
      final card = find.ancestor(of: find.text('GPS (workouts)').last, matching: find.byType(AppCard)).first;
      await t.tap(find.descendant(of: card, matching: find.byType(Switch)));
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
      expect(tr.sense['gps'], isFalse);
    });

    testWidgets('with GPS off a workout starts without asking for location', (t) async {
      await c.setSense('gps', false);
      await show(t, WorkoutScreen(c: c));
      expect(find.textContaining('GPS is off in Settings'), findsOneWidget);
      await t.tap(find.text('Start'));
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await t.pump();
      expect(find.text('Finish'), findsOneWidget);
      expect(tr.gpsCtl.hasListener, isFalse);
      expect(await tr.permission('location'), Perm.denied);
      await t.tap(find.text('Finish'));
      await t.pump();
      expect(find.textContaining('under 30 seconds'), findsOneWidget);
    });

    testWidgets('sleep sensors show off and locked while step counting is off', (t) async {
      await t.runAsync(() => c.setTracking(false));
      await show(t, SensorsScreen(c: c));
      expect(find.textContaining('Turn on step counting first'), findsOneWidget);
      final on = t.widgetList<Switch>(find.byType(Switch)).where((s) => s.value).length;
      expect(on, lessThanOrEqualTo(1)); // only GPS may still be on
    });

    testWidgets('a phone without a light sensor says so', (t) async {
      tr.usage = const UsageRaw(present: {'steps': true, 'motion': true, 'light': false, 'screen': true, 'gps': true});
      await show(t, SensorsScreen(c: c));
      expect(find.text('This phone does not have this sensor.'), findsOneWidget);
    });

    testWidgets('failed usage read shows a message, switches still there', (t) async {
      final bad = _BadUsage()..signals = [];
      final cc = AppController(db, bad, clock: () => DateTime(2026, 12, 21, 12));
      await t.runAsync(() => cc.init());
      await show(t, SensorsScreen(c: cc));
      expect(find.text('Battery use not available'), findsOneWidget);
      expect(find.byType(Switch), findsWidgets);
    });
  });
}

class _BadUsage extends FakeTracker {
  @override
  Future<UsageRaw> readUsage() async => throw TrackerError('x', 'boom');
}
