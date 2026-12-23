import 'package:flutter_test/flutter_test.dart';
import 'package:nadavara/domain/workout.dart';

const t0 = 1700000000000;

// 0.0009 degrees of latitude is about 100 m.
GpsPoint pt(int i, {double acc = 5, double lon = 78.0, double stepLat = 0.0009, int dtS = 70}) =>
    GpsPoint(17.0 + i * stepLat, lon, acc, t0 + i * dtS * 1000);

void main() {
  test('haversine: one degree of latitude is about 111.19 km', () {
    expect(haversineM(0, 0, 1, 0), closeTo(111195, 100));
  });
  test('haversine: same point is 0', () {
    expect(haversineM(17, 78, 17, 78), 0);
  });

  test('straight walk of 10 fixes, 100 m apart = about 900 m', () {
    final t = WorkoutTracker(workoutTypeById('walk'));
    for (var i = 0; i < 10; i++) {
      t.add(pt(i));
    }
    expect(t.distanceM, closeTo(900, 10));
    expect(t.route.length, 10);
  });

  test('poor accuracy fixes are ignored', () {
    final t = WorkoutTracker(workoutTypeById('walk'));
    t.add(pt(0));
    expect(t.add(pt(1, acc: 80)), isFalse);
    expect(t.rejected, 1);
    expect(t.distanceM, 0);
  });

  test('a GPS teleport is ignored', () {
    final t = WorkoutTracker(workoutTypeById('walk'));
    t.add(pt(0));
    // 5 km jump in 70 s
    expect(t.add(GpsPoint(17.045, 78.0, 5, t0 + 70000)), isFalse);
    expect(t.distanceM, 0);
    // next normal fix continues from the last good point
    expect(t.add(pt(1)), isTrue);
    expect(t.distanceM, closeTo(100, 2));
  });

  test('standing still wobble adds nothing', () {
    final t = WorkoutTracker(workoutTypeById('walk'));
    t.add(pt(0));
    for (var i = 1; i < 30; i++) {
      t.add(GpsPoint(17.0 + (i.isEven ? 0.00001 : -0.00001), 78.0, 5, t0 + i * 5000));
    }
    expect(t.distanceM, 0);
  });

  test('invalid coordinates and time going backwards', () {
    final t = WorkoutTracker(workoutTypeById('run'));
    expect(t.add(GpsPoint(double.nan, 78, 5, t0)), isFalse);
    expect(t.add(GpsPoint(95, 78, 5, t0)), isFalse);
    t.add(pt(1));
    expect(t.add(GpsPoint(17.1, 78, 5, t0)), isFalse); // older than last
  });

  test('cycling allows higher speed than walking', () {
    final w = WorkoutTracker(workoutTypeById('walk'));
    final c = WorkoutTracker(workoutTypeById('cycle'));
    for (final t in [w, c]) {
      t.add(const GpsPoint(17.0, 78.0, 5, t0));
    }
    // 100 m in 10 s = 10 m/s
    const p = GpsPoint(17.0009, 78.0, 5, t0 + 10000);
    expect(w.add(p), isFalse);
    expect(c.add(p), isTrue);
  });

  test('pace and formatting', () {
    final t = WorkoutTracker(workoutTypeById('walk'));
    for (var i = 0; i < 12; i++) {
      t.add(pt(i, dtS: 60)); // about 1.1 km in 11 min
    }
    final pace = t.paceSecPerKm(660)!;
    expect(pace, closeTo(600, 15));
    expect(formatPace(600), '10:00');
    expect(formatPace(null), '--');
    expect(formatPace(double.infinity), '--');
    expect(formatPace(119.6), '2:00');
    expect(formatDuration(65), '01:05');
    expect(formatDuration(3725), '1:02:05');
  });

  test('pace is hidden before 100 m', () {
    final t = WorkoutTracker(workoutTypeById('walk'));
    t.add(pt(0));
    expect(t.paceSecPerKm(60), isNull);
  });

  test('calories use MET x kg x hours', () {
    expect(workoutKcal(type: workoutTypeById('run'), weightKg: 70, durationS: 1800),
        closeTo(8.3 * 70 * 0.5, 0.001));
    expect(workoutTypeById('unknown').id, 'walk');
  });
}
