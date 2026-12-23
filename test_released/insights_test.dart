import 'package:flutter_test/flutter_test.dart';
import 'package:nadavara/domain/insights.dart';
import 'package:nadavara/domain/step_log.dart';

Map<String, int> days(DateTime end, List<int> values) {
  // values[0] is `end`, values[1] is the day before, ...
  final m = <String, int>{};
  for (var i = 0; i < values.length; i++) {
    m[dateKey(DateTime(end.year, end.month, end.day - i))] = values[i];
  }
  return m;
}

final today = DateTime(2026, 12, 21); // Monday

void main() {
  group('confidence', () {
    test('levels', () {
      expect(confidenceFrom(hardware: 100, detector: 95), Confidence.high);
      expect(confidenceFrom(hardware: 100, detector: 90), Confidence.high);
      expect(confidenceFrom(hardware: 100, detector: 80), Confidence.medium);
      expect(confidenceFrom(hardware: 100, detector: 70), Confidence.low);
      expect(confidenceFrom(hardware: 0, detector: 0), Confidence.low);
      expect(confidenceFrom(hardware: 0, detector: 50), Confidence.low);
    });
  });

  group('calibration', () {
    test('20 m in 28 steps = 71.4 cm', () {
      expect(strideFromCalibration(meters: 20, steps: 28), closeTo(71.43, 0.01));
    });
    test('rejects unrealistic walks', () {
      expect(strideFromCalibration(meters: 20, steps: 5), isNull);
      expect(strideFromCalibration(meters: 20, steps: 100), isNull); // 20 cm
      expect(strideFromCalibration(meters: 100, steps: 20), isNull); // 5 m
      expect(strideFromCalibration(meters: 0, steps: 30), isNull);
    });
  });

  group('streaks', () {
    test('counts back from today when today is done', () {
      final s = days(today, [9000, 8500, 8200, 3000, 9000]);
      expect(currentStreak(s, 8000, today), 3);
    });
    test('today not done yet: streak continues from yesterday', () {
      final s = days(today, [1200, 8500, 8200, 3000]);
      expect(currentStreak(s, 8000, today), 2);
    });
    test('missing day breaks the streak', () {
      final s = {
        dateKey(today): 9000,
        dateKey(DateTime(2026, 12, 19)): 9000,
      };
      expect(currentStreak(s, 8000, today), 1);
    });
    test('zero when nothing', () {
      expect(currentStreak({}, 8000, today), 0);
    });
    test('a damaged date key is ignored, not a crash', () {
      final s = {'2026-12-20': 9000, '2026-12--8': 9000, 'garbage': 9000, '2026-12-21': 9000};
      expect(longestStreak(s, 8000), 2);
    });
    test('longest streak', () {
      final s = days(today, [9, 9, 1, 9, 9, 9, 9, 1].map((e) => e * 1000).toList());
      expect(longestStreak(s, 8000), 4);
    });
  });

  group('adaptive goal', () {
    test('needs 7 days', () {
      expect(adaptiveGoal(days(DateTime(2026, 12, 20), [5000, 5000, 5000]), today), isNull);
    });
    test('median 6000 -> 6600 -> 6500', () {
      final s = days(DateTime(2026, 12, 20), List.filled(14, 6000));
      expect(adaptiveGoal(s, today), 6500);
    });
    test('clamped low and high', () {
      expect(adaptiveGoal(days(DateTime(2026, 12, 20), List.filled(10, 800)), today), 3000);
      expect(adaptiveGoal(days(DateTime(2026, 12, 20), List.filled(10, 30000)), today), 15000);
    });
    test('ignores days with zero steps', () {
      final vals = [6000, 6000, 6000, 6000, 6000, 6000, 6000, 0, 0, 0];
      expect(adaptiveGoal(days(DateTime(2026, 12, 20), vals), today), 6500);
    });
  });

  group('week summary', () {
    test('average only over days that have data', () {
      final s = days(today, [10000, 8000, 6000]);
      final w = weekSummary(s, today);
      expect(w.total, 24000);
      expect(w.average, 8000);
      expect(w.daysWithData, 3);
      expect(w.bestDaySteps, 10000);
      expect(w.bestDayKey, dateKey(today));
    });
    test('empty week', () {
      final w = weekSummary({}, today);
      expect(w.average, 0);
      expect(w.bestDayKey, isNull);
    });
    test('week change percent', () {
      final s = days(today, List.filled(7, 9000) + List.filled(7, 6000));
      expect(weekChangePercent(s, today), 50);
    });
    test('week change is null with too little data', () {
      final s = days(today, [9000, 9000] + List.filled(7, 6000));
      expect(weekChangePercent(s, today), isNull);
    });
  });

  group('best weekday', () {
    test('null with under 14 days', () {
      expect(bestWeekday(days(DateTime(2026, 12, 20), List.filled(10, 5000)), today), isNull);
    });
    test('finds Saturday', () {
      final m = <String, int>{};
      for (var i = 1; i <= 28; i++) {
        final d = DateTime(2026, 12, 21 - i);
        m[dateKey(d)] = d.weekday == DateTime.saturday ? 12000 : 6000;
      }
      expect(bestWeekday(m, today), DateTime.saturday);
    });
  });

  group('readiness', () {
    test('well rested and normal load = 100 good', () {
      final r = readiness(sleepHours: 8, yesterdaySteps: 7000, avg28Steps: 7000);
      expect(r.score, 100);
      expect(r.level, ReadinessLevel.good);
    });
    test('4 h sleep and heavy day = rest', () {
      final r = readiness(sleepHours: 4, yesterdaySteps: 15000, avg28Steps: 8000);
      // sleep 57.1*0.6 = 34.3 ; load 50*0.4 = 20 -> 54 => easy
      expect(r.score, 54);
      expect(r.level, ReadinessLevel.easy);
    });
    test('2 h sleep = rest', () {
      final r = readiness(sleepHours: 2, yesterdaySteps: 15000, avg28Steps: 8000);
      expect(r.level, ReadinessLevel.rest);
    });
    test('sleep score curve', () {
      expect(sleepScore(7), 100);
      expect(sleepScore(9), 100);
      expect(sleepScore(10), 90);
      expect(sleepScore(14), 60);
      expect(sleepScore(0), 0);
    });
    test('load score curve', () {
      expect(loadScore(5000, 8000), 100);
      expect(loadScore(10000, 8000), 75);
      expect(loadScore(20000, 8000), 50);
      expect(loadScore(5000, 0), 100);
    });
  });

  group('sleep hours', () {
    test('crosses midnight', () {
      expect(sleepHours(DateTime(2026, 12, 20, 23, 30), DateTime(2026, 12, 21, 6, 30)), 7.0);
    });
    test('impossible values', () {
      expect(sleepHours(DateTime(2026, 12, 21, 6), DateTime(2026, 12, 21, 6, 30)), isNull);
      expect(sleepHours(DateTime(2026, 12, 20, 6), DateTime(2026, 12, 21, 6)), isNull);
    });
  });
}
