/// Streaks, goals, weekly insights, readiness and the accuracy badge.
library;

import 'dart:math' as math;
import 'step_log.dart';

enum Confidence { high, medium, low }

/// Compares the hardware counter with the accelerometer detector over the same
/// walk. A small gap means the count can be trusted.
Confidence confidenceFrom({required int hardware, required int detector}) {
  final bigger = math.max(hardware, detector);
  if (bigger == 0) return Confidence.low;
  final gap = (hardware - detector).abs() / bigger;
  if (gap <= 0.10) return Confidence.high;
  if (gap <= 0.25) return Confidence.medium;
  return Confidence.low;
}

/// Stride from a calibration walk of a known distance. Returns null if the
/// result would be unrealistic (so a bad walk never ruins the distance).
double? strideFromCalibration({required double meters, required int steps}) {
  if (steps < 10 || meters <= 0) return null;
  final cm = meters * 100 / steps;
  if (cm < 30 || cm > 140) return null;
  return cm;
}

/// Days in a row (ending today, or yesterday if today is not done yet) with
/// steps >= goal.
int currentStreak(Map<String, int> steps, int goal, DateTime today) {
  var day = DateTime(today.year, today.month, today.day);
  if ((steps[dateKey(day)] ?? 0) < goal) {
    day = DateTime(day.year, day.month, day.day - 1);
  }
  var n = 0;
  while ((steps[dateKey(day)] ?? 0) >= goal) {
    n++;
    day = DateTime(day.year, day.month, day.day - 1);
  }
  return n;
}

int longestStreak(Map<String, int> steps, int goal) {
  final keys = steps.keys.toList()..sort();
  var best = 0, run = 0;
  DateTime? prev;
  for (final k in keys) {
    final DateTime d;
    try {
      d = parseDateKey(k);
    } on FormatException {
      continue; // ignore a damaged date key instead of failing
    }
    final ok = steps[k]! >= goal;
    if (!ok) {
      run = 0;
    } else {
      final consecutive = prev != null &&
          DateTime(prev.year, prev.month, prev.day + 1) == d;
      run = consecutive && run > 0 ? run + 1 : 1;
      best = math.max(best, run);
    }
    prev = d;
  }
  return best;
}

double median(List<int> v) {
  if (v.isEmpty) return 0;
  final s = [...v]..sort();
  final m = s.length ~/ 2;
  return s.length.isOdd ? s[m].toDouble() : (s[m - 1] + s[m]) / 2.0;
}

/// Suggests a daily goal from the last 28 days: median x 1.1, rounded to the
/// nearest 500, between 3,000 and 15,000. Needs at least 7 days of data.
int? adaptiveGoal(Map<String, int> steps, DateTime today) {
  final vals = <int>[];
  for (var i = 1; i <= 28; i++) {
    final d = DateTime(today.year, today.month, today.day - i);
    final v = steps[dateKey(d)];
    if (v != null && v > 0) vals.add(v);
  }
  if (vals.length < 7) return null;
  final raw = median(vals) * 1.1;
  final rounded = (raw / 500).round() * 500;
  return rounded.clamp(3000, 15000);
}

class WeekSummary {
  const WeekSummary({
    required this.total,
    required this.average,
    required this.daysWithData,
    required this.bestDayKey,
    required this.bestDaySteps,
  });
  final int total;
  final int average;
  final int daysWithData;
  final String? bestDayKey;
  final int bestDaySteps;
}

/// Summary of the 7 days ending at [endDay] (inclusive).
WeekSummary weekSummary(Map<String, int> steps, DateTime endDay) {
  var total = 0, days = 0, best = 0;
  String? bestKey;
  for (var i = 0; i < 7; i++) {
    final k = dateKey(DateTime(endDay.year, endDay.month, endDay.day - i));
    final v = steps[k];
    if (v == null) continue;
    days++;
    total += v;
    if (v > best) {
      best = v;
      bestKey = k;
    }
  }
  return WeekSummary(
    total: total,
    average: days == 0 ? 0 : (total / days).round(),
    daysWithData: days,
    bestDayKey: bestKey,
    bestDaySteps: best,
  );
}

/// Percent change from last week's average to this week's, or null when there
/// is not enough data to compare honestly (fewer than 3 days in either week).
int? weekChangePercent(Map<String, int> steps, DateTime today) {
  final thisWeek = weekSummary(steps, today);
  final lastWeek = weekSummary(steps, DateTime(today.year, today.month, today.day - 7));
  if (thisWeek.daysWithData < 3 || lastWeek.daysWithData < 3) return null;
  if (lastWeek.average == 0) return null;
  return (((thisWeek.average - lastWeek.average) / lastWeek.average) * 100).round();
}

const weekdayNames = [
  'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'
];

/// Weekday (1=Mon..7=Sun) with the highest average over the last 28 days, or
/// null when fewer than 14 days of data exist.
int? bestWeekday(Map<String, int> steps, DateTime today) {
  final sums = List<int>.filled(8, 0);
  final counts = List<int>.filled(8, 0);
  var n = 0;
  for (var i = 1; i <= 28; i++) {
    final d = DateTime(today.year, today.month, today.day - i);
    final v = steps[dateKey(d)];
    if (v == null) continue;
    n++;
    sums[d.weekday] += v;
    counts[d.weekday]++;
  }
  if (n < 14) return null;
  int? bestDay;
  double bestAvg = -1;
  for (var w = 1; w <= 7; w++) {
    if (counts[w] == 0) continue;
    final avg = sums[w] / counts[w];
    if (avg > bestAvg) {
      bestAvg = avg;
      bestDay = w;
    }
  }
  return bestDay;
}

enum ReadinessLevel { good, easy, rest }

class Readiness {
  const Readiness(this.score, this.level);
  final int score;
  final ReadinessLevel level;
}

double sleepScore(double hours) {
  if (hours <= 0) return 0;
  if (hours < 7) return hours / 7 * 100;
  if (hours <= 9) return 100;
  return math.max(60, 100 - (hours - 9) * 10);
}

double loadScore(int yesterdaySteps, double avg28) {
  if (avg28 <= 0) return 100;
  final ratio = yesterdaySteps / avg28;
  if (ratio <= 1.0) return 100;
  if (ratio >= 1.5) return 50;
  return 100 - (ratio - 1.0) / 0.5 * 50;
}

/// Readiness = 60% last night's sleep + 40% yesterday's load.
Readiness readiness({
  required double sleepHours,
  required int yesterdaySteps,
  required double avg28Steps,
}) {
  final s = 0.6 * sleepScore(sleepHours) + 0.4 * loadScore(yesterdaySteps, avg28Steps);
  final score = s.round().clamp(0, 100);
  final level = score >= 75
      ? ReadinessLevel.good
      : (score >= 50 ? ReadinessLevel.easy : ReadinessLevel.rest);
  return Readiness(score, level);
}

/// Hours between bedtime and wake time. Handles crossing midnight. Returns
/// null for impossible values (under 1 h or over 16 h).
double? sleepHours(DateTime bed, DateTime wake) {
  final h = wake.difference(bed).inMinutes / 60.0;
  if (h < 1 || h > 16) return null;
  return h;
}
