import 'package:flutter_test/flutter_test.dart';
import 'package:nadavara/domain/step_log.dart';

int ms(int y, int mo, int d, int h, [int mi = 0, int s = 0]) =>
    DateTime(y, mo, d, h, mi, s).millisecondsSinceEpoch;

void main() {
  test('first snapshot is only a starting point', () {
    final r = processSnapshots([Snapshot(ms(2026, 12, 21, 8), 5000)], null);
    expect(r.steps, isEmpty);
    expect(r.last, Snapshot(ms(2026, 12, 21, 8), 5000));
  });

  test('simple increase within a day', () {
    final r = processSnapshots([
      Snapshot(ms(2026, 12, 21, 8), 1000),
      Snapshot(ms(2026, 12, 21, 9), 1800),
      Snapshot(ms(2026, 12, 21, 12), 3000),
    ], null);
    expect(r.steps['2026-12-21'], 2000);
  });

  test('restart of the phone: counter resets to a small number', () {
    final r = processSnapshots([
      Snapshot(ms(2026, 12, 21, 8), 9000),
      Snapshot(ms(2026, 12, 21, 20), 9500),
      Snapshot(ms(2026, 12, 21, 22), 300), // restarted, 300 steps since boot
    ], null);
    expect(r.steps['2026-12-21'], 500 + 300);
  });

  test('steps across midnight are split by time', () {
    // 22:00 -> 02:00 is 4 h; 2 h each side, 400 steps => 200 / 200
    final r = processSnapshots([
      Snapshot(ms(2026, 12, 21, 22), 1000),
      Snapshot(ms(2026, 12, 22, 2), 1400),
    ], null);
    expect(r.steps['2026-12-21'], 200);
    expect(r.steps['2026-12-22'], 200);
    expect(r.steps.values.reduce((a, b) => a + b), 400);
  });

  test('gap over several days never loses or invents steps', () {
    final r = processSnapshots([
      Snapshot(ms(2026, 12, 21, 12), 0),
      Snapshot(ms(2026, 12, 24, 12), 3000),
    ], null);
    expect(r.steps.values.reduce((a, b) => a + b), 3000);
    expect(r.steps.length, 4);
  });

  test('impossible rate is clamped (sensor glitch)', () {
    final r = processSnapshots([
      Snapshot(ms(2026, 12, 21, 8, 0, 0), 1000),
      Snapshot(ms(2026, 12, 21, 8, 1, 0), 900000),
    ], null);
    expect(r.steps['2026-12-21'], 360); // 6 steps/s * 60 s
  });

  test('processing in two batches equals one batch', () {
    final all = [
      Snapshot(ms(2026, 12, 21, 8), 100),
      Snapshot(ms(2026, 12, 21, 9), 700),
      Snapshot(ms(2026, 12, 21, 10), 1500),
      Snapshot(ms(2026, 12, 21, 11), 2600),
    ];
    final one = processSnapshots(all, null);
    final a = processSnapshots(all.sublist(0, 2), null);
    final b = processSnapshots(all.sublist(2), a.last);
    expect(a.steps['2026-12-21']! + b.steps['2026-12-21']!,
        one.steps['2026-12-21']);
  });

  test('re-sending old snapshots does not double count', () {
    final all = [
      Snapshot(ms(2026, 12, 21, 8), 100),
      Snapshot(ms(2026, 12, 21, 9), 700),
    ];
    final a = processSnapshots(all, null);
    final b = processSnapshots(all, a.last);
    expect(b.steps, isEmpty);
  });

  test('unsorted input is handled', () {
    final r = processSnapshots([
      Snapshot(ms(2026, 12, 21, 10), 1500),
      Snapshot(ms(2026, 12, 21, 8), 100),
      Snapshot(ms(2026, 12, 21, 9), 700),
    ], null);
    expect(r.steps['2026-12-21'], 1400);
  });

  test('active time: brisk walking minutes only', () {
    // 5 min at 120 steps/min (active) then 5 min at 10 steps/min (not active)
    final r = processSnapshots([
      Snapshot(ms(2026, 12, 21, 8, 0), 0),
      Snapshot(ms(2026, 12, 21, 8, 5), 600),
      Snapshot(ms(2026, 12, 21, 8, 10), 650),
    ], null);
    expect(r.activeSeconds['2026-12-21'], 300);
  });

  test('long idle gap is not counted as active time', () {
    final r = processSnapshots([
      Snapshot(ms(2026, 12, 21, 8, 0), 0),
      Snapshot(ms(2026, 12, 21, 9, 0), 5000),
    ], null);
    expect(r.activeSeconds, isEmpty);
    expect(r.steps['2026-12-21'], 5000);
  });

  test('date helpers', () {
    expect(dateKey(DateTime(2026, 1, 5)), '2026-01-05');
    expect(parseDateKey('2026-01-05'), DateTime(2026, 1, 5));
  });
}
