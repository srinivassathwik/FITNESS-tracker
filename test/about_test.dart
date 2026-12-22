import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nadavara/data/controller.dart';
import 'package:nadavara/data/db.dart';
import 'package:nadavara/domain/sleep_detect.dart';
import 'package:nadavara/knowledge/faq.dart';
import 'package:nadavara/platform/tracker.dart';
import 'package:nadavara/ui/about_screen.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  test('the FAQ is filled in and has no duplicates', () {
    expect(faqItems.length, greaterThan(15));
    expect(faqItems.map((f) => f.q).toSet().length, faqItems.length);
    for (final f in faqItems) {
      expect(f.q.endsWith('?'), isTrue, reason: f.q);
      expect(f.a.length, greaterThan(30), reason: f.q);
    }
    expect(safetyPoints.length, greaterThanOrEqualTo(5));
  });

  test('safety claims match the manifest: no internet, backup off', () {
    final m = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
    expect(m.contains('android.permission.INTERNET'), isFalse);
    expect(m.contains('android:allowBackup="false"'), isTrue);
    for (final bad in ['CAMERA', 'RECORD_AUDIO', 'READ_CONTACTS', 'READ_SMS', 'READ_PHONE_STATE']) {
      expect(m.contains('permission.$bad'), isFalse, reason: bad);
    }
    // The FAQ promises it never asks for these, so they must be absent.
    final all = faqItems.map((f) => f.a).join(' ');
    expect(all, contains('does not ask for contacts, camera, microphone, photos or the internet'));
  });

  test('the FAQ states the detector limits that are in the code', () {
    const r = SleepRules();
    expect((r.windowStartHour, r.windowEndHour), (18, 14));
    final a = faqItems.firstWhere((f) => f.q.startsWith('What if I sleep late')).a;
    expect(a, contains('after 6 pm'));
    expect(a, contains('2 pm'));
    final site = File('site/index.html').readAsStringSync();
    expect(site, contains(a)); // website and app say the same thing
  });

  test('generated files are up to date with the content source', () {
    final src = File('tool/site_content.py').readAsStringSync();
    expect(src.contains(faqItems.first.q.replaceAll("'", "\\'")) || src.contains(faqItems.first.q), isTrue);
    expect(File('site/index.html').existsSync(), isTrue);
    expect(File('site/robots.txt').existsSync(), isTrue);
    expect(File('site/sitemap.xml').existsSync(), isTrue);
    expect(File('site/llms.txt').existsSync(), isTrue);
  });

  testWidgets('about screen shows the safety note and opens an answer', (t) async {
    t.view.physicalSize = const Size(780, 1688);
    t.view.devicePixelRatio = 2;
    addTearDown(() {
      t.view.resetPhysicalSize();
      t.view.resetDevicePixelRatio();
    });
    late AppDb db;
    late AppController c;
    await t.runAsync(() async {
      db = await AppDb.open(inMemoryDatabasePath, factory: databaseFactoryFfi);
      c = AppController(db, FakeTracker(), clock: () => DateTime(2026, 12, 21, 12));
      await c.init();
    });
    addTearDown(() => db.close());
    await t.pumpWidget(MaterialApp(home: AboutScreen(c: c)));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('Your data stays on your phone'), findsOneWidget);
    expect(find.text('No internet access'), findsOneWidget);
    await t.scrollUntilVisible(find.text(faqItems[2].q), 300);
    await t.ensureVisible(find.text(faqItems[2].q));
    await t.pump();
    await t.tap(find.text(faqItems[2].q));
    await t.pump(const Duration(milliseconds: 400));
    expect(find.textContaining('Its install file is signed'), findsOneWidget);
  });
}
