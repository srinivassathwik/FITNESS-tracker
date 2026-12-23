/// Turns "how long was each sensor switched on" into an ESTIMATE of battery use.
///
/// Android does not tell an app the exact battery drain of each sensor, so:
///   estimate (mAh) = hours switched on x power rating
/// where the rating is what the phone itself reports for that sensor
/// (Sensor.getPower), plus a small stated allowance for the wake-ups that
/// batching needs. GPS has no such rating, so a typical 30 mA is assumed.
/// These are rough, and real use is usually lower because readings are batched.
library;

/// GPS has no sensor power rating on Android: typical figure assumed.
const gpsAssumedMa = 30.0;

/// Extra average draw while the motion sensor is on: the phone is woken about
/// every 5 minutes to collect its readings.
const motionWakeupMa = 0.2;

/// Tiny cost of waking for each screen on/off event.
const screenEventMa = 0.01;

/// A typical phone battery, only used to say "about x % of a battery".
const typicalBatteryMah = 4500.0;

const sensorNames = ['steps', 'screen', 'motion', 'light', 'gps'];

const sensorLabels = {
  'steps': 'Step counter',
  'screen': 'Screen on/off',
  'motion': 'Motion',
  'light': 'Light',
  'gps': 'GPS (workouts)',
};

const sensorBlurb = {
  'steps': 'The phone\'s own step chip. Needed for counting.',
  'screen': 'Notes when the screen turns on or off, to guess when you sleep.',
  'motion': 'Accelerometer, checked in 5 minute batches, to see if you are lying still.',
  'light': 'Light sensor, a hint about how dark the room is. Never decides on its own.',
  'gps': 'Only while a workout is recording.',
};

enum UseLevel { low, medium, high }

String levelLabel(UseLevel l) => switch (l) {
      UseLevel.low => 'Low',
      UseLevel.medium => 'Medium',
      UseLevel.high => 'High',
    };

/// Raw numbers from the Android side.
class UsageRaw {
  const UsageRaw({this.msByDay = const {}, this.powerMa = const {}, this.present = const {}});

  /// sensor -> yyyymmdd -> milliseconds switched on
  final Map<String, Map<String, int>> msByDay;

  /// sensor -> mA rating reported by the phone (negative or missing = unknown)
  final Map<String, double> powerMa;

  /// sensor -> does this phone have it
  final Map<String, bool> present;
}

class SensorRow {
  const SensorRow({
    required this.name,
    required this.label,
    required this.present,
    required this.onMsToday,
    required this.mahToday,
    required this.mahWeek,
    required this.level,
    required this.ratingKnown,
    required this.avgMaWhenOn,
  });
  final String name, label;
  final bool present;
  final int onMsToday;
  final double mahToday, mahWeek;
  final UseLevel level;

  /// false when the phone gave no rating and a typical figure was assumed
  final bool ratingKnown;
  final double avgMaWhenOn;

  double get hoursToday => onMsToday / 3600000.0;
}

class UsageSummary {
  const UsageSummary({required this.rows, required this.dayTotals, required this.todayTotal});
  final List<SensorRow> rows; // biggest use today first

  /// last 7 days, oldest first: (date, total mAh)
  final List<(DateTime, double)> dayTotals;
  final double todayTotal;
  double get todayPercentOfBattery => todayTotal / typicalBatteryMah * 100;
}

String dayKeyOf(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}${d.month.toString().padLeft(2, '0')}${d.day.toString().padLeft(2, '0')}';

/// Average draw while on, for one sensor.
(double, bool) averageMa(String name, UsageRaw raw) {
  final rated = raw.powerMa[name];
  final known = rated != null && rated >= 0;
  switch (name) {
    case 'gps':
      return (gpsAssumedMa, false);
    case 'screen':
      return (screenEventMa, true);
    case 'motion':
      return ((known ? rated : 0.3) + motionWakeupMa, known);
    default:
      return (known ? rated : 0.2, known);
  }
}

double mahOf(double ma, int ms) => ma * ms / 3600000.0;

/// Daily use below 5 mAh is low, up to 20 medium, above that high.
UseLevel levelOf(double mahPerDay) =>
    mahPerDay < 5 ? UseLevel.low : (mahPerDay < 20 ? UseLevel.medium : UseLevel.high);

UsageSummary summarize(UsageRaw raw, DateTime now) {
  final days = [for (var i = 6; i >= 0; i--) DateTime(now.year, now.month, now.day - i)];
  final today = dayKeyOf(now);
  final rows = <SensorRow>[];
  final totals = List<double>.filled(7, 0);
  for (final n in sensorNames) {
    final (ma, known) = averageMa(n, raw);
    final byDay = raw.msByDay[n] ?? const <String, int>{};
    final msToday = byDay[today] ?? 0;
    var week = 0.0;
    for (var i = 0; i < 7; i++) {
      final ms = byDay[dayKeyOf(days[i])] ?? 0;
      final m = mahOf(ma, ms < 0 ? 0 : ms);
      totals[i] += m;
      week += m;
    }
    final mt = mahOf(ma, msToday < 0 ? 0 : msToday);
    rows.add(SensorRow(
      name: n,
      label: sensorLabels[n]!,
      present: raw.present[n] ?? (n == 'screen'),
      onMsToday: msToday < 0 ? 0 : msToday,
      mahToday: mt,
      mahWeek: week,
      level: levelOf(mt),
      ratingKnown: known,
      avgMaWhenOn: ma,
    ));
  }
  rows.sort((a, b) => b.mahToday.compareTo(a.mahToday));
  return UsageSummary(
    rows: rows,
    dayTotals: [for (var i = 0; i < 7; i++) (days[i], totals[i])],
    todayTotal: totals[6],
  );
}

/// Daily limits a person can pick for the battery alert, in mAh (0 = no alert).
const usageLimits = {0: 'Off', 11: '0.25%', 23: '0.5%', 45: '1%'};
const defaultUsageLimit = 23;

class UsageAlert {
  const UsageAlert(this.totalMah, this.top);
  final double totalMah;
  final SensorRow top; // the sensor that used the most today
}

/// Non-null when today's estimate for all sensors together has passed [limitMah].
UsageAlert? usageAlertFor(UsageSummary u, int limitMah) =>
    limitMah <= 0 || u.rows.isEmpty || u.todayTotal < limitMah ? null : UsageAlert(u.todayTotal, u.rows.first);
