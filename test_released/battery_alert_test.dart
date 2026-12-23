import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nadavara/data/controller.dart';
import 'package:nadavara/data/db.dart';
import 'package:nadavara/domain/profile.dart';
import 'package:nadavara/domain/sensor_usage.dart';
import 'package:nadavara/platform/tracker.dart';
import 'package:nadavara/ui/sensors_screen.dart';
import 'package:nadavara/ui/today.dart';
import 'package:nadavara/ui/widgets.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

UsageRaw gps(int minutes) => UsageRaw(
      msByDay: {'gps': {'20261221': minutes * 60000}},
      present: const {'steps': true, 'motion': true, 'light': true, 'screen': true, 'gps': true},
    );

void main() {
  sqfliteFfiInit();
  late AppDb db;
  late FakeTracker tr;
  late AppController c;
  var day = 21;
  setUp(() async {
    day = 21;
    db = await AppDb.open(inMemoryDatabasePath, factory: databaseFactoryFfi);
    tr = FakeTracker();
    c = AppController(db, tr, clock: () => DateTime(2026, 12, day, 12));
    await c.init();
    await c.completeOnboarding(
        UserProfile(name: 'S', sex: Sex.male, birthDate: DateTime(1996, 6, 15), heightCm: 170, weightKg: 70,
            goal: Goal.maintain, dietPref: DietPref.veg), 8000);
  });
  tearDown(() => db.close());

  test('quiet below the limit, alert above it, naming the biggest sensor', () async {
    tr.usage = gps(40); // 20 mAh
    await c.sync();
    expect(c.usageAlert, isNull);
    tr.usage = gps(60); // 30 mAh
    await c.sync();
    expect(c.usageAlert!.top.name, 'gps');
    expect(c.usageAlert!.totalMah, closeTo(30, 0.01));
  });

  test('the chosen limit is used and remembered; Off means never', () async {
    tr.usage = gps(40);
    await c.setUsageLimit(11);
    expect(c.usageAlert, isNotNull);
    final again = AppController(db, tr, clock: () => DateTime(2026, 12, 21, 12));
    await again.init();
    expect(again.usageLimit, 11);
    tr.usage = gps(900);
    await c.setUsageLimit(0);
    expect(c.usageAlert, isNull);
  });

  test('hidden for today only', () async {
    tr.usage = gps(60);
    await c.sync();
    await c.hideUsageAlert();
    await c.sync();
    expect(c.usageAlert, isNull);
    day = 22;
    tr.usage = const UsageRaw(msByDay: {'gps': {'20261222': 3600000}});
    await c.sync();
    expect(c.usageAlert, isNotNull);
  });

  test('a failed reading never blocks the steps', () async {
    final bad = AppController(db, _Bad(), clock: () => DateTime(2026, 12, 21, 12));
    await bad.init();
    expect(bad.loadError, isNull);
    expect(bad.usageAlert, isNull);
  });

  Future<void> show(WidgetTester t, Widget Function() w, {bool still = false}) async {
    t.view.physicalSize = const Size(780, 8000);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(
        home: MediaQuery(
            data: MediaQueryData(size: const Size(390, 4000), disableAnimations: still),
            child: ListenableBuilder(listenable: c, builder: (_, _) => w()))));
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
    await t.pump(const Duration(milliseconds: 300));
  }

  testWidgets('Today shows the alert and Hide removes it', (t) async {
    tr.usage = gps(60);
    await t.runAsync(c.sync);
    await show(t, () => TodayScreen(c: c));
    expect(find.text('Sensors are using more battery today'), findsOneWidget);
    expect(find.textContaining('Most of it is GPS'), findsOneWidget);
    expect(find.text('See sensors'), findsOneWidget);
    await t.tap(find.text('Hide for today'));
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
    await t.pump();
    expect(find.text('Sensors are using more battery today'), findsNothing);
  });

  testWidgets('the limit can be changed on the sensors screen', (t) async {
    await show(t, () => SensorsScreen(c: c));
    await t.tap(find.text('1%'));
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
    await t.pump();
    expect(c.usageLimit, 45);
  });

  testWidgets('no animation when the phone asks for reduced motion', (t) async {
    await show(t, () => const Appear(child: Text('hi')), still: true);
    expect(find.byType(TweenAnimationBuilder<double>), findsNothing);
    expect(find.text('hi'), findsOneWidget);
  });
}

class _Bad extends FakeTracker {
  @override
  Future<UsageRaw> readUsage() async => throw TrackerError('x', 'boom');
}
