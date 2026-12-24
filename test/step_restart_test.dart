import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:nadavara/domain/step_log.dart';

int ms(int h, [int m = 0, int s = 0]) => DateTime(2026, 12, 23, h, m, s).millisecondsSinceEpoch;
/// Moment each run of the phone began. Run 7 had been on for three weeks.
final began = {7: ms(0) - 21 * 86400000, 8: ms(10, 30)};
Snapshot sn(int t, int c, [int? boot = 7]) => Snapshot(t, c, boot, boot == null ? null : t - began[boot]!);
int total(List<Snapshot> l, [Snapshot? prev]) =>
    processSnapshots(l, prev).steps.values.fold(0, (a, b) => a + b);

/// The phone's counter holds every step since it was switched on. Mistaking a lower
/// number for a restart once added all of them (155,832 on one real phone).
void main() {
  for (final boot in [7, null]) {
    final how = boot == null ? 'old readings without a restart number' : 'readings with a restart number';
    group(how, () {
      test('a number 2 lower than before adds nothing', () {
        expect(total([sn(ms(20), 155700, boot), sn(ms(20, 1), 155698, boot), sn(ms(20, 2), 155750, boot)]), 50);
      });
      test('a lower number after a whole night adds nothing', () {
        expect(total([sn(ms(1), 155700, boot), sn(ms(9), 155698, boot), sn(ms(9, 1), 155720, boot)]), 20);
      });
      test('a false zero in between adds nothing', () {
        expect(total([sn(ms(8), 155700, boot), sn(ms(8, 1), 0, boot), sn(ms(8, 2), 155750, boot)]), 50);
      });
      test('a false zero as the very first number adds nothing', () {
        expect(total([sn(ms(8), 0, boot), sn(ms(8, 0, 5), 155700, boot), sn(ms(8, 5), 155760, boot)]), 60);
      });
      test('jumping up and down many times adds nothing extra', () {
        final l = <Snapshot>[];
        for (var i = 0; i < 100; i++) {
          l.add(sn(ms(8, 0, i * 2), i.isEven ? 155700 : 155690, boot));
        }
        expect(total(l), 0);
      });
    });
  }

  test('a real restart counts the steps since the restart', () {
    expect(total([sn(ms(8), 9000), sn(ms(10), 9500), sn(ms(11), 300, 8), sn(ms(11, 10), 500, 8)]), 500 + 300 + 200);
  });

  test('a real restart is seen even when the new number is already higher', () {
    expect(total([sn(ms(8), 100), sn(ms(11), 150, 8)]), 150);
    // also when the phone has by now been on longer than it was before
    expect(total([Snapshot(ms(8), 100, 7, 3600000), Snapshot(ms(14), 150, 8, 5 * 3600000)]), 150);
  });

  test('a restart can never add more than a person could walk since the last reading', () {
    expect(total([sn(ms(8), 9000), Snapshot(ms(8, 1), 80000, 8, 20000)]), 120); // on for 20 seconds
  });

  test('a counter that starts over without a restart is accepted after ten minutes', () {
    final l = [sn(ms(8), 9000), sn(ms(8, 1), 10), sn(ms(8, 5), 60), sn(ms(8, 12), 200), sn(ms(8, 20), 400)];
    expect(total(l), 390); // from 10 up to 400
    // the same when the app opens between the readings
    Snapshot? prev, low;
    var sum = 0;
    for (final s in l) {
      final r = processSnapshots([s], prev, low: low);
      prev = r.last;
      low = r.low;
      sum += r.steps.values.fold(0, (a, b) => a + b);
    }
    expect(sum, 390);
  });

  test('a false zero that lasts all night adds nothing in the morning', () {
    final l = [sn(ms(0), 155700), for (var h = 1; h < 9; h++) sn(ms(h), 0), sn(ms(9), 155730)];
    expect(total(l), 30);
    final stuck = [sn(ms(0), 155700), for (var h = 1; h < 9; h++) sn(ms(h), 40), sn(ms(9), 155730)];
    expect(total(stuck), 30);
  });

  test('ignored readings are marked as handled, so they are not read again', () {
    final r = processSnapshots([sn(ms(8), 500), sn(ms(8, 1), 400)], null);
    expect(r.last!.counter, 500);
    expect(r.seenTo, ms(8, 1));
  });

  test('300 simulated phones with zeros, dips, sleep and restarts: exact every time', () {
    final rnd = math.Random(24);
    for (var phone = 0; phone < 300; phone++) {
      began.removeWhere((k, _) => k > 8);
      var counter = 1000 + rnd.nextInt(300000), boot = 7, t = ms(6), truth = 0;
      final l = [sn(t, counter, boot)];
      while (t < ms(22)) {
        t += (1 + rnd.nextInt(40)) * 60000;
        final x = rnd.nextInt(10);
        if (x == 0) {
          boot++;
          began[boot] = t - 45000;
          counter = rnd.nextInt(60); // steps taken since the restart
          truth += counter;
          l.add(sn(t, counter, boot));
        } else if (x == 1) {
          l.add(sn(t, 0, boot)); // hiccup, then the true number again
          l.add(sn(t += 3000, counter, boot));
        } else if (x == 2) {
          l.add(sn(t, math.max(0, counter - 1 - rnd.nextInt(30)), boot));
          l.add(sn(t += 3000, counter, boot));
        } else {
          final n = rnd.nextInt(60);
          counter += n;
          truth += n;
          l.add(sn(t, counter, boot));
        }
      }
      // End on a true number so that nothing is still waiting.
      l.add(sn(t + 60000, counter, boot));
      Snapshot? prev, low;
      var spare = 0, sum = 0;
      while (l.isNotEmpty) {
        final n = 1 + rnd.nextInt(l.length);
        final r = processSnapshots(l.sublist(0, n), prev, allowance: spare, low: low);
        l.removeRange(0, n);
        prev = r.last;
        low = r.low;
        spare = r.allowance;
        sum += r.steps.values.fold(0, (a, b) => a + b);
      }
      expect(sum, truth, reason: 'phone $phone');
    }
  });

  // ---- each problem found by the independent review of the first 1.1.4 draft ----
  Snapshot run(int t, int c, int boot, int upH) => Snapshot(t, c, boot, upH * 3600000 + (t - ms(8)));

  test('review 1: Android restarting by itself, with the phone still on, is no restart', () {
    expect(total([run(ms(8), 155700, 7, 500), run(ms(8, 5), 155710, 8, 500)]), 10);
    expect(total([run(ms(8), 155700, 7, 500), run(ms(16), 155710, 8, 500)]), 10);
  });

  test('review 2: a zero saved by an older version is never a starting point', () {
    expect(total([sn(ms(7), 155700), sn(ms(7, 5), 155720)], Snapshot(ms(0) - 3600000, 0)), 20);
    final r = processSnapshots([sn(ms(8, 5), 30000)], Snapshot(ms(8), 0), allowance: maxAllowance);
    expect(r.steps, isEmpty);
  });

  test('review 3: hiccups right after an update from an older version', () {
    expect(total([sn(ms(9), 40), sn(ms(17), 155730)], Snapshot(ms(8), 155700)), 30);
    expect(total([sn(ms(8, 1), 40), sn(ms(8, 6), 155730)], Snapshot(ms(8), 155700)), 30);
    // two old readings still waiting: 40 looked like a restart, then the truth returns
    expect(total([Snapshot(ms(9), 40), sn(ms(17), 155730)], Snapshot(ms(8), 155700)), lessThanOrEqualTo(40));
  });

  test('review 4: a counter that seemed to start over and then comes back', () {
    final l = [sn(ms(8), 155700), sn(ms(8, 1), 40), sn(ms(8, 20), 41), sn(ms(16), 155730)];
    expect(total(l), 30);
    final many = [
      sn(ms(8), 155700),
      for (var i = 0; i < 12; i++) sn(ms(8, 1 + i * 2), 40 + i),
      for (var i = 0; i < 20; i++) sn(ms(9, i * 2), 155730),
    ];
    expect(total(many), 30);
    // the same, handed over one by one
    Snapshot? prev, low, before;
    var sum = 0, added = 0, spare = 0;
    for (final s in l) {
      final r = processSnapshots([s], prev, allowance: spare, low: low, before: before, addedSince: added);
      prev = r.last; low = r.low; before = r.before; added = r.addedSince; spare = r.allowance;
      sum += r.steps.values.fold(0, (a, b) => a + b);
    }
    expect(sum, 30);
  });

  test('review 5: a wrongly set clock never stops the counting', () {
    final now = ms(20);
    final year = 365 * 86400000;
    Snapshot at(int t, int c, int real) => Snapshot(t, c, 7, 500 * 3600000 + real);
    var r = processSnapshots([at(ms(8), 1000, 0), at(ms(9) + year, 1500, 3600000)], null, nowMs: now);
    expect(r.steps.values.fold(0, (a, b) => a + b), 500);
    expect(r.steps.keys, everyElement(startsWith('2026-12')));
    r = processSnapshots([at(ms(10), 2100, 7200000)], r.last, allowance: r.allowance, nowMs: now);
    expect(r.steps, {'2026-12-23': 600}); // clock set back again: goes on at once
    // a future reading left by an older version: one new start, then normal
    r = processSnapshots([sn(ms(10), 5000), sn(ms(11), 5600)], Snapshot(ms(9) + year, 4000), nowMs: now);
    expect(r.steps, {'2026-12-23': 600});
  });

  test('review 6: no single gap can add more than a very long walk', () {
    expect(total([sn(ms(8), 155700), sn(ms(16), 900000)]), maxAllowance);
  });

  test('review 7: steps handed over late after a restart are kept', () {
    expect(total([Snapshot(ms(8), 9000, 7, 9000000), Snapshot(ms(8, 40), 31, 8, 1800000),
        Snapshot(ms(8, 40, 5), 2000, 8, 1805000)]), 2000);
  });
}
