/// GPS workout maths: distance from location points, with filters that
/// throw away bad GPS fixes so a drifting signal does not add fake distance.
library;

import 'dart:math' as math;

class GpsPoint {
  const GpsPoint(this.lat, this.lon, this.accuracyM, this.tMs);
  final double lat;
  final double lon;
  final double accuracyM;
  final int tMs;
}

/// Great-circle distance in metres.
double haversineM(double lat1, double lon1, double lat2, double lon2) {
  const r = 6371000.0;
  double rad(double d) => d * math.pi / 180;
  final dLat = rad(lat2 - lat1);
  final dLon = rad(lon2 - lon1);
  final a = math.pow(math.sin(dLat / 2), 2) +
      math.cos(rad(lat1)) * math.cos(rad(lat2)) * math.pow(math.sin(dLon / 2), 2);
  return 2 * r * math.asin(math.min(1.0, math.sqrt(a)));
}

class WorkoutType {
  const WorkoutType(this.id, this.label, this.met, this.maxSpeedMs);
  final String id;
  final String label;

  /// Metabolic equivalent from the Compendium of Physical Activities.
  final double met;

  /// Any move faster than this between two fixes is a GPS jump.
  final double maxSpeedMs;
}

const workoutTypes = <WorkoutType>[
  WorkoutType('walk', 'Walk', 3.5, 4.5),
  WorkoutType('run', 'Run', 8.3, 10.0),
  WorkoutType('hike', 'Hike', 6.0, 4.5),
  WorkoutType('cycle', 'Cycle', 6.8, 18.0),
];

WorkoutType workoutTypeById(String id) =>
    workoutTypes.firstWhere((t) => t.id == id, orElse: () => workoutTypes.first);

class WorkoutTracker {
  WorkoutTracker(this.type, {this.maxAccuracyM = 30, this.minMoveM = 3});

  final WorkoutType type;
  final double maxAccuracyM;
  final double minMoveM;

  double _distanceM = 0;
  GpsPoint? _last;
  final List<List<double>> route = [];
  int rejected = 0;

  double get distanceM => _distanceM;

  /// Returns true if the point was used.
  bool add(GpsPoint p) {
    if (!p.lat.isFinite || !p.lon.isFinite || p.lat.abs() > 90 || p.lon.abs() > 180) {
      rejected++;
      return false;
    }
    if (p.accuracyM > maxAccuracyM) {
      rejected++;
      return false;
    }
    final last = _last;
    if (last == null) {
      _last = p;
      route.add([p.lat, p.lon]);
      return true;
    }
    final dt = (p.tMs - last.tMs) / 1000.0;
    if (dt <= 0) {
      rejected++;
      return false;
    }
    final d = haversineM(last.lat, last.lon, p.lat, p.lon);
    if (d < minMoveM) return false; // standing still: GPS wobble
    if (d / dt > type.maxSpeedMs) {
      rejected++;
      return false; // teleport
    }
    _distanceM += d;
    _last = p;
    route.add([p.lat, p.lon]);
    return true;
  }

  /// Average pace in seconds per km, or null before 100 m.
  double? paceSecPerKm(int elapsedS) {
    if (_distanceM < 100) return null;
    return elapsedS / (_distanceM / 1000);
  }
}

double workoutKcal({
  required WorkoutType type,
  required double weightKg,
  required int durationS,
}) =>
    type.met * weightKg * (durationS / 3600.0);

String formatPace(double? secPerKm) {
  if (secPerKm == null || !secPerKm.isFinite || secPerKm <= 0 || secPerKm > 3600) {
    return '--';
  }
  final m = secPerKm ~/ 60;
  final s = (secPerKm % 60).round();
  final mm = s == 60 ? m + 1 : m;
  final ss = s == 60 ? 0 : s;
  return "$mm:${ss.toString().padLeft(2, '0')}";
}

String formatDuration(int seconds) {
  final h = seconds ~/ 3600;
  final m = (seconds % 3600) ~/ 60;
  final s = seconds % 60;
  String t(int n) => n.toString().padLeft(2, '0');
  return h > 0 ? '$h:${t(m)}:${t(s)}' : '${t(m)}:${t(s)}';
}
