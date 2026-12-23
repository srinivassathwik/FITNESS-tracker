import 'package:flutter_test/flutter_test.dart';
import 'package:nadavara/domain/sensor_usage.dart';

const h = 3600000;
final now = DateTime(2026, 12, 22, 15);

UsageRaw raw({Map<String, Map<String, int>>? ms, Map<String, double>? power}) => UsageRaw(
      msByDay: ms ?? {},
      powerMa: power ?? {'steps': 0.2, 'motion': 0.25, 'light': 0.1},
      present: {'steps': true, 'motion': true, 'light': true, 'gps': true},
    );

void main() {
  test('mAh = hours on x rating', () {
    expect(mahOf(0.25, 24 * h), closeTo(6.0, 1e-9));
    expect(mahOf(30, h ~/ 2), closeTo(15.0, 1e-9));
    expect(mahOf(10, 0), 0);
  });

  test('levels: under 5 low, 5 to 20 medium, 20 and over high', () {
    expect(levelOf(0), UseLevel.low);
    expect(levelOf(4.99), UseLevel.low);
    expect(levelOf(5), UseLevel.medium);
    expect(levelOf(19.9), UseLevel.medium);
    expect(levelOf(20), UseLevel.high);
  });

  test('GPS uses the assumed 30 mA and is flagged as an assumption', () {
    final (ma, known) = averageMa('gps', raw());
    expect(ma, gpsAssumedMa);
    expect(known, false);
  });

  test('motion adds the wake-up allowance on top of the phone rating', () {
    final (ma, known) = averageMa('motion', raw());
    expect(ma, closeTo(0.25 + motionWakeupMa, 1e-9));
    expect(known, true);
  });

  test('missing or negative rating falls back to a typical figure and says so', () {
    final (ma, known) = averageMa('light', raw(power: {'light': -1}));
    expect(ma, 0.2);
    expect(known, false);
    final (m2, k2) = averageMa('steps', raw(power: {}));
    expect(m2, 0.2);
    expect(k2, false);
  });

  test('summary ranks the biggest user first and totals the day', () {
    final s = summarize(
        raw(ms: {
          'steps': {'20261222': 15 * h},
          'motion': {'20261222': 10 * h},
          'gps': {'20261222': h}, // a one hour workout
        }),
        now);
    expect(s.rows.first.name, 'gps');
    expect(s.rows.first.mahToday, closeTo(30, 1e-9));
    expect(s.rows.first.level, UseLevel.high);
    final motion = s.rows.firstWhere((r) => r.name == 'motion');
    expect(motion.mahToday, closeTo(10 * (0.25 + motionWakeupMa), 1e-9));
    expect(s.todayTotal, closeTo(s.rows.fold<double>(0, (a, r) => a + r.mahToday), 1e-9));
    expect(s.todayPercentOfBattery, closeTo(s.todayTotal / 4500 * 100, 1e-9));
  });

  test('week chart has 7 days, oldest first, ends today', () {
    final s = summarize(
        raw(ms: {
          'steps': {'20261216': 24 * h, '20261222': 12 * h, '20261201': 24 * h}, // 12-01 is too old
        }),
        now);
    expect(s.dayTotals.length, 7);
    expect(s.dayTotals.first.$1, DateTime(2026, 12, 16));
    expect(s.dayTotals.last.$1, DateTime(2026, 12, 22));
    expect(s.dayTotals.first.$2, closeTo(24 * 0.2, 1e-9));
    expect(s.dayTotals.last.$2, closeTo(12 * 0.2, 1e-9));
    final steps = s.rows.firstWhere((r) => r.name == 'steps');
    expect(steps.mahWeek, closeTo(36 * 0.2, 1e-9)); // the old day is excluded
  });

  test('no data at all is all zeros and does not crash', () {
    final s = summarize(const UsageRaw(), now);
    expect(s.todayTotal, 0);
    expect(s.rows.length, sensorNames.length);
    expect(s.rows.every((r) => r.level == UseLevel.low), true);
  });

  test('negative milliseconds from a bad clock are treated as zero', () {
    final s = summarize(raw(ms: {'steps': {'20261222': -5 * h}}), now);
    expect(s.todayTotal, 0);
  });

  test('day key is zero padded', () {
    expect(dayKeyOf(DateTime(2026, 1, 5)), '20260105');
  });

  test('missing sensors are marked not present', () {
    final s = summarize(
        const UsageRaw(present: {'light': false}, powerMa: {}), now);
    expect(s.rows.firstWhere((r) => r.name == 'light').present, false);
  });
}
