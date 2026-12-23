import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:nadavara/data/controller.dart';
import 'package:nadavara/data/db.dart';
import 'package:nadavara/domain/step_log.dart';
import 'package:nadavara/platform/tracker.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

int ms(int h, [int m = 0, int s = 0]) => DateTime(2026, 12, 21, h, m, s).millisecondsSinceEpoch;

void main() {
  sqfliteFfiInit();

  test('BUG 1: a walk with the phone asleep is not thrown away', () {
    // 08:00 value 1000. Phone sleeps in the pocket for an hour of walking (6000 steps).
    // On waking, the old value is saved again at 09:00, the real one a minute later.
    final r = processSnapshots(
        [Snapshot(ms(8), 1000), Snapshot(ms(9), 1000), Snapshot(ms(9, 1), 7000)], null);
    expect(r.steps['2026-12-21'], 6000);
  });

  test('BUG 2: two refreshes at the same time do not count steps twice', () async {
    final db = await AppDb.open(inMemoryDatabasePath, factory: databaseFactoryFfi);
    final tr = FakeTracker();
    final c = AppController(db, tr, clock: () => DateTime(2026, 12, 21, 12));
    await c.init();
    await c.setTracking(true);
    await db.clearLastSnapshot();
    tr.snaps = [Snapshot(ms(8), 1000), Snapshot(ms(8, 10), 1800)];
    await Future.wait([c.sync(), c.sync(), c.sync()]);
    expect(c.todaySteps, 800);
    await db.close();
  });

  test('a glitch is still cut down, even with unused possible steps', () {
    // One idle hour, then a nonsense jump of 5 million in a minute.
    final r = processSnapshots(
        [Snapshot(ms(8), 1000), Snapshot(ms(9), 1000), Snapshot(ms(9, 1), 5000000)], null);
    expect(r.steps['2026-12-21'], 6 * 3660);
    expect(processSnapshots([Snapshot(ms(0), 0), Snapshot(ms(20), 0)], null).allowance, maxAllowance);
  });

  test('the sleeping walk is kept even when the app refreshed in between', () async {
    final db = await AppDb.open(inMemoryDatabasePath, factory: databaseFactoryFfi);
    final tr = FakeTracker();
    final c = AppController(db, tr, clock: () => DateTime(2026, 12, 21, 12));
    await c.init();
    await c.setTracking(true);
    await db.clearLastSnapshot();
    tr.snaps = [Snapshot(ms(8), 1000), Snapshot(ms(9), 1000)];
    await c.sync();
    tr.snaps = [Snapshot(ms(9, 1), 7000)];
    await c.sync();
    expect(c.todaySteps, 6000);
    await db.close();
  });

  test('the live number moves without a full refresh, and never doubles', () async {
    final db = await AppDb.open(inMemoryDatabasePath, factory: databaseFactoryFfi);
    final tr = FakeTracker();
    final c = AppController(db, tr, clock: () => DateTime(2026, 12, 21, 12));
    await c.init();
    await c.setTracking(true);
    await db.clearLastSnapshot();
    tr.snaps = [Snapshot(ms(10), 100), Snapshot(ms(10, 1), 200)];
    await Future.wait([c.refreshSteps(), c.sync(), c.refreshSteps()]);
    expect(c.todaySteps, 100);
    var told = 0;
    c.addListener(() => told++);
    await c.refreshSteps();
    expect(told, 0); // nothing new: the screen is not redrawn
    tr.snaps = [Snapshot(ms(10, 2), 230)];
    await c.refreshSteps();
    expect(c.todaySteps, 130);
    expect(told, 1);
    await c.setTracking(false);
    tr.snaps = [Snapshot(ms(10, 5), 900)];
    await c.refreshSteps();
    expect(c.todaySteps, 130); // off means off
    await db.close();
  });

  test('delete all wins against a refresh running at the same moment', () async {
    final db = await AppDb.open(inMemoryDatabasePath, factory: databaseFactoryFfi);
    final tr = FakeTracker();
    final c = AppController(db, tr, clock: () => DateTime(2026, 12, 21, 12));
    await c.init();
    await c.setTracking(true);
    await db.clearLastSnapshot();
    tr.snaps = [Snapshot(ms(8), 1000), Snapshot(ms(8, 10), 1800)];
    await Future.wait([c.refreshSteps(), c.eraseAll()]);
    await c.sync();
    expect(c.todaySteps, 0);
    await db.close();
  });

  test('200 simulated days: total is exact however the phone sleeps', () {
    final rnd = math.Random(7);
    for (var day = 0; day < 200; day++) {
      var counter = 5000, truth = 0, t = ms(6);
      final snaps = [Snapshot(t, counter)];
      while (t < ms(22)) {
        final minutes = 1 + rnd.nextInt(60);
        final walked = rnd.nextBool() ? rnd.nextInt(minutes * 130) : 0; // up to 130 steps a minute
        final asleep = rnd.nextBool();
        t += minutes * 60000;
        if (asleep) snaps.add(Snapshot(t, counter)); // old number repeated on waking
        counter += walked;
        truth += walked;
        t += 1000 + rnd.nextInt(5000);
        snaps.add(Snapshot(t, counter));
      }
      // handed over in random portions, like real app openings
      Snapshot? prev;
      var spare = 0, sum = 0;
      while (snaps.isNotEmpty) {
        final n = 1 + rnd.nextInt(snaps.length);
        final r = processSnapshots(snaps.sublist(0, n), prev, allowance: spare);
        snaps.removeRange(0, n);
        prev = r.last;
        spare = r.allowance;
        sum += r.steps.values.fold(0, (a, b) => a + b);
      }
      expect(sum, truth, reason: 'day $day');
    }
  });
}
