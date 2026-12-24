// ignore_for_file: invalid_use_of_visible_for_testing_member
// Renders the real screens to PNG files for a visual check.
// Run: flutter test tool/shots_test.dart
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nadavara/data/controller.dart';
import 'package:nadavara/data/db.dart';
import 'package:nadavara/domain/profile.dart';
import 'package:nadavara/domain/sensor_usage.dart';
import 'package:nadavara/domain/step_log.dart';
import 'package:nadavara/main.dart';
import 'package:nadavara/platform/tracker.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const fontDir = '/home/claude/tools/fl/flutter/bin/cache/artifacts/material_fonts';
const out = '/home/claude/shots';
int _n = 0;

Future<void> loadFonts() async {
  Future<void> load(String family, List<String> files) async {
    final l = FontLoader(family);
    for (final f in files) {
      final b = File('$fontDir/$f').readAsBytesSync();
      l.addFont(Future.value(ByteData.view(b.buffer)));
    }
    await l.load();
  }

  await load('Ahem', ['Roboto-Regular.ttf']);
  await load('Roboto', ['Roboto-Regular.ttf', 'Roboto-Medium.ttf', 'Roboto-Bold.ttf', 'Roboto-Black.ttf', 'Roboto-Light.ttf']);
  for (final w in [400, 500, 600, 700, 800]) {
    final b = File('assets/fonts/PlusJakartaSans-$w.ttf').readAsBytesSync();
    final l = FontLoader('PlusJakartaSans')..addFont(Future.value(ByteData.view(b.buffer)));
    await l.load();
  }
  await load('MaterialIcons', ['MaterialIcons-Regular.otf']);
}

Future<void> shot(WidgetTester t, String name) async {
  await t.runAsync(() async {
    final boundary = t.renderObject<RenderRepaintBoundary>(find.byType(RepaintBoundary).first);
    final ui.Image img = await boundary.toImage(pixelRatio: 2);
    final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
    File('$out/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}

Future<void> settle(WidgetTester t) async {
  await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
  await t.pump(const Duration(milliseconds: 100));
  await t.pump(const Duration(milliseconds: 600));
}

UserProfile prof() => UserProfile(
    name: 'Surya', sex: Sex.male, birthDate: DateTime(1996, 6, 15),
    heightCm: 170, weightKg: 70, goal: Goal.lose, dietPref: DietPref.veg);

Future<AppController> boot(WidgetTester t,
    {bool onboarded = true, bool data = true, String theme = 'system', FakeTracker? tr, bool tracking = true}) async {
  t.view.physicalSize = const Size(390, 844) * 2;
  t.view.devicePixelRatio = 2;
  late AppController c;
  await t.runAsync(() async {
    final path = '/tmp/shot_${_n++}.db';
    if (File(path).existsSync()) File(path).deleteSync();
    final db = await AppDb.open(path, factory: databaseFactoryFfi);
    final tracker = tr ?? FakeTracker();
    c = AppController(db, tracker, clock: () => DateTime(2026, 12, 21, 12));
    await c.init();
    if (onboarded) {
      await c.completeOnboarding(prof(), 8000);
      await c.setThemeMode(theme);
      if (tracking) await c.setTracking(true);
    }
    if (data) {
      final steps = <String, int>{};
      final vals = [8450, 9120, 6200, 10400, 7300, 5100, 8800, 9500, 4300, 7700, 8200, 6900, 11200, 8000,
        7400, 6100, 9900, 8300, 7100, 5600, 8600, 9100, 6700, 7800, 10100, 8400, 7200, 6400, 9300, 8100];
      for (var i = 0; i < vals.length; i++) {
        steps[dateKey(DateTime(2026, 12, 21 - i))] = vals[i];
      }
      // days before Dec 1
      for (var i = 0; i < 60; i++) {
        final d = DateTime(2026, 12, 21 - 30 - i);
        steps[dateKey(d)] = 5000 + (i * 137) % 5000;
      }
      await db.applyStepResult(StepLogResult(steps, {'2026-12-21': 2700}, null));
      await c.addSleep(DateTime(2026, 12, 20, 23, 15), DateTime(2026, 12, 21, 6, 40));
      for (var i = 1; i <= 5; i++) {
        await db.saveSleep(SleepRecord(dateKey(DateTime(2026, 12, 21 - i)),
            DateTime(2026, 12, 20 - i, 23).millisecondsSinceEpoch,
            DateTime(2026, 12, 21 - i, 5 + (i % 3), 30).millisecondsSinceEpoch));
      }
      final route = [for (var i = 0; i < 40; i++) [17.385 + i * 0.0003 + (i % 7) * 0.0001, 78.486 + (i * 0.0004) * (i < 20 ? 1 : 0.6) + (i > 20 ? 0.0002 * (i - 20) : 0)]];
      await c.addWorkout(WorkoutRecord(
          startMs: DateTime(2026, 12, 20, 7).millisecondsSinceEpoch,
          endMs: DateTime(2026, 12, 20, 7, 38).millisecondsSinceEpoch,
          type: 'walk', distanceM: 3180, steps: 4200, kcal: 155, route: route.map((e) => e.map((n) => n.toDouble()).toList()).toList()));
      await c.sync();
    }
  });
  await t.pumpWidget(buildAppForTest(c));
  await settle(t);
  return c;
}

Future<void> tab(WidgetTester t, String name) async {
  await t.tap(find.text(name).last);
  await settle(t);
}

void main() {
  sqfliteFfiInit();
  setUpAll(loadFonts);

  for (final dark in [false, true]) {
    final s = dark ? 'dark' : 'light';
    testWidgets('screens $s', (t) async {
      final c = await boot(t, theme: s);
      await shot(t, 'today_$s');
      await tab(t, 'Trends');
      await shot(t, 'trends_$s');
      await tab(t, 'Workout');
      await shot(t, 'workout_$s');
      await tab(t, 'Sleep');
      await shot(t, 'sleep_$s');
      await tab(t, 'Coach');
      await t.tap(find.text('Make me a meal plan'));
      await settle(t);
      await shot(t, 'coach_$s');
      await tab(t, 'Today');
      await t.tap(find.byTooltip('Settings'));
      await settle(t);
      await shot(t, 'settings_$s');
      expect(c.profile, isNotNull);
    });
  }

  for (final dark in [false, true]) {
    final s = dark ? 'dark' : 'light';
    testWidgets('new in 1.1 $s', (t) async {
      int ms(int d, int h, [int m = 0]) => DateTime(2026, 12, d, h, m).millisecondsSinceEpoch;
      final tr = FakeTracker()
        ..signals = ['${ms(20, 18)},S,0', '${ms(20, 22)},1', '${ms(20, 23)},0', '${ms(21, 6, 30)},1', '${ms(21, 6, 45)},0']
        ..sense = {'sleep': true, 'screen': true, 'motion': true, 'light': false}
        ..usage = UsageRaw(
          msByDay: {
            for (final (n, h) in [('steps', 12), ('screen', 12), ('motion', 9), ('gps', 0)])
              n: {for (var i = 0; i < 7; i++) dayKeyOf(DateTime(2026, 12, 21 - i)): (h - (i % 3) * (h > 0 ? 1 : 0)) * 3600000},
          }..['gps'] = {'20261221': 40 * 60000, '20261218': 60 * 60000},
          powerMa: const {'steps': 0.1, 'motion': 0.25, 'light': 0.15},
          present: const {'steps': true, 'motion': true, 'light': true, 'screen': true, 'gps': true},
        );
      final c = await boot(t, theme: s, data: false, tr: tr);
      await t.runAsync(c.sync);
      await settle(t);
      await shot(t, 'n_today_$s');
      await tab(t, 'Sleep');
      await shot(t, 'n_sleep_$s');
      await tab(t, 'Coach');
      await shot(t, 'n_coach_start_$s');
      await t.tap(find.text('Show me strength exercises at home'));
      await settle(t);
      await settle(t);
      await shot(t, 'n_coach_answer_$s');
      await tab(t, 'Today');
      await t.tap(find.byTooltip('Settings'));
      await settle(t);
      await t.scrollUntilVisible(find.text('Sensors and battery'), 200, scrollable: find.byType(Scrollable).last);
      await t.tap(find.text('Sensors and battery'));
      await settle(t);
      await shot(t, 'n_sensors_$s');
      await t.drag(find.byType(ListView).last, const Offset(0, -900));
      await settle(t);
      await shot(t, 'n_sensors2_$s');
      await t.tap(find.byTooltip('Back'));
      await settle(t);
      await t.scrollUntilVisible(find.text('Safety and how it works'), 200, scrollable: find.byType(Scrollable).last);
      await settle(t);
      await t.tap(find.text('Safety and how it works'));
      await settle(t);
      await shot(t, 'n_about_$s');
    });
  }

  for (final th in ['light', 'dark']) {
    testWidgets('odd day $th', (t) async {
      final c = await boot(t, theme: th, data: false);
      await t.runAsync(() async {
        await c.db.applyStepResult(StepLogResult({'2026-12-20': 155832}, {'2026-12-20': 60}, null));
        await c.sync();
      });
      await settle(t);
      await shot(t, 'n_odd_day_$th');
      await t.tap(find.text('Correct it'));
      await settle(t);
      await shot(t, 'n_odd_fix_$th');
    });
  }

  testWidgets('empty and onboarding', (t) async {
    await boot(t, onboarded: false, data: false);
    await shot(t, 'onboarding_welcome');
    await t.scrollUntilVisible(find.text('Get started'), 200, scrollable: find.byType(Scrollable).first);
    await t.tap(find.text('Get started'));
    await settle(t);
    await shot(t, 'onboarding_profile');
  });

  testWidgets('new user empty screens', (t) async {
    await boot(t, data: false, tracking: false);
    await shot(t, 'empty_today');
    await tab(t, 'Trends');
    await shot(t, 'empty_trends');
    await tab(t, 'Workout');
    await shot(t, 'empty_workout');
    await tab(t, 'Sleep');
    await shot(t, 'empty_sleep');
  });

  testWidgets('empty dark and errors', (t) async {
    await boot(t, data: false, theme: 'dark', tracking: false);
    await shot(t, 'empty_today_dark');
    t.view.resetPhysicalSize();
    final tr = FakeTracker()..stepSensor = false;
    await boot(t, data: false, tr: tr, tracking: false);
    await shot(t, 'error_nosensor');
  });
}
