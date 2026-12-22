import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nadavara/data/controller.dart';
import 'package:nadavara/data/db.dart';
import 'package:nadavara/domain/profile.dart';
import 'package:nadavara/domain/step_log.dart';
import 'package:nadavara/main.dart';
import 'package:nadavara/platform/tracker.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

UserProfile prof({DateTime? birth, HealthFlags flags = const HealthFlags()}) => UserProfile(
    name: 'Surya', sex: Sex.male, birthDate: birth ?? DateTime(1996, 6, 15),
    heightCm: 170, weightKg: 70, goal: Goal.maintain, dietPref: DietPref.veg, flags: flags);

class Rig {
  late AppDb db;
  late FakeTracker tr;
  late AppController c;
}

Future<Rig> boot(WidgetTester t, {bool onboarded = true, FakeTracker? tracker, UserProfile? profile,
    Map<String, int>? steps, Size size = const Size(390, 844)}) async {
  t.view.physicalSize = size * 2;
  t.view.devicePixelRatio = 2;
  addTearDown(() {
    t.view.resetPhysicalSize();
    t.view.resetDevicePixelRatio();
  });
  final r = Rig();
  await t.runAsync(() async {
    r.db = await AppDb.open(inMemoryDatabasePath, factory: databaseFactoryFfi);
    r.tr = tracker ?? FakeTracker();
    r.c = AppController(r.db, r.tr, clock: () => DateTime(2026, 12, 21, 12));
    await r.c.init();
    if (onboarded) await r.c.completeOnboarding(profile ?? prof(), 8000);
    if (steps != null) {
      await r.db.applyStepResult(StepLogResult(steps, {}, null));
      await r.c.sync();
    }
  });
  addTearDown(() => r.db.close());
  await t.pumpWidget(buildAppForTest(r.c));
  await t.pump(const Duration(milliseconds: 100));
  return r;
}

Future<void> settle(WidgetTester t) async {
  await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
  await t.pump(const Duration(milliseconds: 100));
  await t.pump(const Duration(milliseconds: 500));
}

Future<void> tapText(WidgetTester t, String s) async {
  await t.ensureVisible(find.text(s).first);
  await t.tap(find.text(s).first);
  await settle(t);
}

void main() {
  sqfliteFfiInit();

  testWidgets('new user sees onboarding, privacy promise and can continue', (t) async {
    await boot(t, onboarded: false);
    expect(find.text('Welcome to NadavaRa'), findsOneWidget);
    expect(find.textContaining('no internet access'), findsOneWidget);
    await tapText(t, 'Get started');
    expect(find.text('About you'), findsOneWidget);
  });

  testWidgets('profile form rejects impossible values with clear messages', (t) async {
    await boot(t, onboarded: false);
    await tapText(t, 'Get started');
    await t.ensureVisible(find.text('Continue'));
    await t.tap(find.text('Continue'));
    await t.pump();
    await t.ensureVisible(find.text('Enter your name.'));
    expect(find.text('Enter your name.'), findsOneWidget);
    expect(find.text('Choose your date of birth.'), findsOneWidget);
    expect(find.text('Enter your height in cm.'), findsOneWidget);
    await t.enterText(find.widgetWithText(TextFormField, 'Your first name'), 'Surya');
    await t.enterText(find.widgetWithText(TextFormField, 'Height (cm)'), '20');
    await t.enterText(find.widgetWithText(TextFormField, 'Weight (kg)'), '500');
    await t.ensureVisible(find.text('Continue'));
    await t.tap(find.text('Continue'));
    await t.pump();
    expect(find.textContaining('Height should be between'), findsOneWidget);
    expect(find.textContaining('Weight should be between'), findsOneWidget);
  });

  testWidgets('empty Today screen for a brand-new user', (t) async {
    await boot(t);
    expect(find.text('Hello, Surya'), findsOneWidget);
    expect(find.text('Counting is off'), findsOneWidget);
    expect(find.text('No steps yet'), findsOneWidget);
    await t.scrollUntilVisible(find.textContaining('Accuracy not checked yet'), 200,
        scrollable: find.byType(Scrollable).first);
    expect(find.textContaining('Accuracy not checked yet'), findsOneWidget);
  });

  testWidgets('switching counting on shows state and waiting message', (t) async {
    final r = await boot(t);
    await t.tap(find.byType(Switch).first);
    await settle(t);
    expect(r.tr.tracking, isTrue);
    expect(find.text('Counting steps'), findsOneWidget);
    expect(find.text('Waiting for your first steps'), findsOneWidget);
  });

  testWidgets('permission blocked explains how to fix it', (t) async {
    final tr = FakeTracker()
      ..perms['activity'] = Perm.blocked
      ..nextRequestResult = Perm.blocked;
    final r = await boot(t, tracker: tr);
    await t.tap(find.byType(Switch).first);
    await settle(t);
    expect(find.text('Allow physical activity'), findsOneWidget);
    await t.tap(find.text('Open settings'));
    await settle(t);
    expect(r.tr.openSettingsCalls, 1);
  });

  testWidgets('phone without a step counter shows an error card', (t) async {
    await boot(t, tracker: FakeTracker()..stepSensor = false);
    expect(find.text('No step counter on this phone'), findsOneWidget);
    expect(find.byType(Switch), findsNothing);
  });

  testWidgets('Today with data shows numbers, chart and streak', (t) async {
    await boot(t, steps: {
      '2026-12-21': 8450, '2026-12-20': 9000, '2026-12-19': 8100, '2026-12-18': 3000,
    });
    expect(find.text('8,450'), findsOneWidget);
    expect(find.text('Goal reached'), findsOneWidget);
    await t.scrollUntilVisible(find.textContaining('3-day streak'), 200,
        scrollable: find.byType(Scrollable).first);
    expect(find.text('Last 7 days'), findsOneWidget);
    expect(find.textContaining('3-day streak'), findsOneWidget);
  });

  testWidgets('load error shows retry card and the app stays usable', (t) async {
    final tr = _FlakyTracker();
    final r = await boot(t, tracker: tr);
    tr.fail = true;
    await t.runAsync(() => r.c.sync());
    await t.pump();
    expect(find.text('Steps not updated'), findsOneWidget);
    expect(find.textContaining('Your saved data is safe'), findsOneWidget);
    tr.fail = false;
    await tapText(t, 'Try again');
    expect(find.text('Steps not updated'), findsNothing);
  });

  testWidgets('every tab opens and shows its empty state', (t) async {
    await boot(t);
    await tapText(t, 'Trends');
    expect(find.text('Your trends will show here'), findsOneWidget);
    await tapText(t, 'Workout');
    expect(find.text('No workouts yet'), findsOneWidget);
    await tapText(t, 'Sleep');
    expect(find.text('Log your first night'), findsOneWidget);
    await tapText(t, 'Coach');
    expect(find.text('Your daily plan'), findsOneWidget);
  });

  testWidgets('trends range buttons work', (t) async {
    await boot(t, steps: {'2026-12-21': 5000, '2026-12-20': 7000});
    await tapText(t, 'Trends');
    expect(find.text('Steps a day'), findsOneWidget);
    await tapText(t, '30 days');
    expect(find.text('Tap a bar to see its number.'), findsOneWidget);
    await tapText(t, 'Year');
    expect(find.text('Average steps a day, by month'), findsOneWidget);
  });

  testWidgets('coach answers from the library and refuses to guess', (t) async {
    await boot(t);
    await tapText(t, 'Coach');
    await tapText(t, 'How much protein do I need?');
    expect(find.textContaining('58-70 g of protein'), findsOneWidget);
    await t.enterText(find.byType(TextField), 'which stock should I buy');
    await t.tap(find.byIcon(Icons.send));
    await t.pump();
    expect(find.textContaining('I will not guess'), findsOneWidget);
  });

  testWidgets('coach hides numbers for a teenager', (t) async {
    await boot(t, profile: prof(birth: DateTime(2012, 1, 1)));
    await tapText(t, 'Coach');
    expect(find.textContaining('Calorie targets are not given under 18'), findsOneWidget);
    expect(find.textContaining('kcal'), findsNothing);
  });

  testWidgets('dark mode applies and everything still builds', (t) async {
    final r = await boot(t);
    await t.runAsync(() => r.c.setThemeMode('dark'));
    await t.pump(const Duration(milliseconds: 100));
    await t.pump(const Duration(milliseconds: 500));
    final ctx = t.element(find.byType(Scaffold).first);
    expect(Theme.of(ctx).brightness, Brightness.dark);
    for (final tab in ['Trends', 'Workout', 'Sleep', 'Coach', 'Today']) {
      await tapText(t, tab);
    }
  });

  testWidgets('settings: goal, theme, erase confirmation', (t) async {
    final r = await boot(t);
    await t.tap(find.byTooltip('Settings'));
    await settle(t);
    expect(find.text('Count my steps'), findsOneWidget);
    await t.tap(find.byTooltip('Raise goal by 500 steps'));
    await settle(t);
    expect(r.c.goal, 8500);
    await t.scrollUntilVisible(find.text('Delete all my data'), 300,
        scrollable: find.byType(Scrollable).first);
    await tapText(t, 'Delete all my data');
    expect(find.text('Delete all my data?'), findsOneWidget);
    await t.tap(find.text('Keep my data'));
    await settle(t);
    expect(r.c.profile, isNotNull);
    await tapText(t, 'Delete all my data');
    await t.tap(find.text('Delete everything'));
    await settle(t);
    expect(r.c.profile, isNull);
    expect(find.text('Welcome to NadavaRa'), findsOneWidget);
  });

  testWidgets('small screen with large text does not overflow', (t) async {
    t.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await boot(t, size: const Size(320, 640), steps: {'2026-12-21': 4000});
    for (final tab in ['Trends', 'Workout', 'Sleep', 'Coach', 'Today']) {
      await tapText(t, tab);
      expect(t.takeException(), isNull, reason: 'overflow on $tab');
    }
  });
}

class _FlakyTracker extends FakeTracker {
  bool fail = false;
  @override
  Future<List<Snapshot>> readSnapshots() async {
    if (fail) throw TrackerError('x', 'Sensor service not responding.');
    return super.readSnapshots();
  }
}
