import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nadavara/data/controller.dart';
import 'package:nadavara/data/db.dart';
import 'package:nadavara/platform/tracker.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// A database file made with the exact tables of version 1.0.0, filled with data,
/// must open in the new version with nothing lost.
void main() {
  sqfliteFfiInit();

  test('data saved by version 1.0.0 is all there after an update', () async {
    final dir = Directory.systemTemp.createTempSync('nadavara_update');
    addTearDown(() => dir.deleteSync(recursive: true));
    final path = '${dir.path}/nadavara.db';
    final ddl = [
      'CREATE TABLE days(date TEXT PRIMARY KEY, steps INTEGER NOT NULL, active_sec INTEGER NOT NULL DEFAULT 0)',
      'CREATE TABLE workouts(id INTEGER PRIMARY KEY AUTOINCREMENT, start_ms INTEGER NOT NULL, end_ms INTEGER NOT NULL, type TEXT NOT NULL, distance_m REAL NOT NULL, steps INTEGER NOT NULL, kcal REAL NOT NULL, route TEXT NOT NULL)',
      'CREATE TABLE sleep(date TEXT PRIMARY KEY, bed_ms INTEGER NOT NULL, wake_ms INTEGER NOT NULL)',
      'CREATE TABLE weights(date TEXT PRIMARY KEY, kg REAL NOT NULL)',
      'CREATE TABLE kv(k TEXT PRIMARY KEY, v TEXT NOT NULL)',
    ];
    final old = await databaseFactoryFfi.openDatabase(path,
        options: OpenDatabaseOptions(version: 1, onCreate: (d, _) async {
          for (final s in ddl) {
            await d.execute(s);
          }
        }));
    int ms(int d, int h) => DateTime(2026, 12, d, h).millisecondsSinceEpoch;
    await old.insert('days', {'date': '2026-12-20', 'steps': 7421, 'active_sec': 3600});
    await old.insert('workouts', {
      'start_ms': ms(20, 7), 'end_ms': ms(20, 8), 'type': 'walk', 'distance_m': 4200.0, 'steps': 5600, 'kcal': 210.0,
      'route': '[[17.38,78.48],[17.39,78.49]]',
    });
    await old.insert('sleep', {'date': '2026-12-20', 'bed_ms': ms(19, 23), 'wake_ms': ms(20, 7)});
    await old.insert('weights', {'date': '2026-12-20', 'kg': 71.5});
    await old.insert('kv', {'k': 'goal', 'v': '9000'});
    await old.insert('kv', {'k': 'theme', 'v': 'dark'});
    await old.close();

    final db = await AppDb.open(path, factory: databaseFactoryFfi);
    final c = AppController(db, FakeTracker(), clock: () => DateTime(2026, 12, 21, 12));
    await c.init();
    expect(c.loadError, isNull);
    expect(c.goal, 9000);
    expect(c.themeMode, 'dark');
    expect(c.sleep.single.hours, 8);
    final csv = await db.exportCsv();
    for (final v in ['7421', '4200', '71.5']) {
      expect(csv, contains(v));
    }
    await db.close();
  });

  test('every release file gets one shared version code, and updates are resumed', () {
    expect(File('android/gradle.properties').readAsStringSync(), contains('force-version-code-ignoring-abi=true'));
    final code = int.parse(RegExp(r'^version: .*\+(\d+)$', multiLine: true)
        .firstMatch(File('pubspec.yaml').readAsStringSync())!
        .group(1)!);
    expect(code, greaterThan(4999)); // above every code used up to 1.1.1
    final m = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
    expect(m, contains('MY_PACKAGE_REPLACED'));
    expect(m, contains('android:hasFragileUserData="true"'));
  });

  test('the website offers the all-phones download first, both clearly visible', () {
    final h = File('site/index.html').readAsStringSync();
    final uni = h.indexOf('<a class="btn" href="NadavaRa-universal.apk');
    final small = h.indexOf('<a class="btn alt" href="NadavaRa-arm64.apk');
    expect(uni, greaterThan(0));
    expect(small, greaterThan(uni));
    expect(h, contains('Do not uninstall, and your data stays'));
  });
}
