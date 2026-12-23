import 'dart:math' as math;
import 'package:flutter_test/flutter_test.dart';
import 'package:nadavara/domain/step_detector.dart';

/// Simulates a phone at 50 Hz. A walker produces vertical acceleration at the
/// step frequency (one bump per step) on top of gravity, plus sensor noise.
int run({
  required double seconds,
  required double stepHz,
  required double amplitude,
  double noise = 0.05,
  double hz = 50,
  int seed = 1,
  double startAt = 0,
  double stopAt = double.infinity,
  StepDetector? det,
}) {
  final d = det ?? StepDetector();
  final rnd = math.Random(seed);
  final n = (seconds * hz).round();
  for (var i = 0; i < n; i++) {
    final t = i / hz;
    final active = t >= startAt && t < stopAt;
    final bump = active ? amplitude * math.sin(2 * math.pi * stepHz * t) : 0;
    final z = 9.81 + bump + (rnd.nextDouble() - 0.5) * 2 * noise;
    final x = (rnd.nextDouble() - 0.5) * 2 * noise;
    final y = (rnd.nextDouble() - 0.5) * 2 * noise;
    d.addSample(t, x, y, z);
  }
  return d.steps;
}

void main() {
  group('walking is counted within 5%', () {
    for (final hz in [1.4, 1.7, 2.0, 2.3]) {
      for (final amp in [1.5, 2.5, 4.0]) {
        test('step rate $hz Hz, amplitude $amp', () {
          final expected = 60 * hz;
          final got = run(seconds: 60, stepHz: hz, amplitude: amp);
          final err = (got - expected).abs() / expected;
          expect(err, lessThan(0.05),
              reason: 'expected ~$expected, got $got');
        });
      }
    }
  });

  group('false steps are rejected', () {
    test('phone lying still for 5 minutes = 0', () {
      expect(run(seconds: 300, stepHz: 2, amplitude: 0), 0);
    });
    test('strong noise but no rhythm stays low', () {
      expect(run(seconds: 120, stepHz: 2, amplitude: 0, noise: 0.4), lessThan(5));
    });
    test('fast shaking at 6 Hz is not walking', () {
      expect(run(seconds: 30, stepHz: 6, amplitude: 4), lessThan(10));
    });
    test('very slow sway at 0.2 Hz is not walking', () {
      expect(run(seconds: 60, stepHz: 0.2, amplitude: 3), 0);
    });
    test('only 5 steps then stop is not counted', () {
      // 5 steps at 2 Hz = 2.5 s of movement
      final d = StepDetector();
      final got = run(seconds: 30, stepHz: 2, amplitude: 3, stopAt: 2.5, det: d);
      expect(got, 0);
    });
  });

  group('pauses', () {
    test('walk 30 s, stand 20 s, walk 30 s', () {
      final d = StepDetector();
      final rnd = math.Random(3);
      const hz = 50.0;
      for (var i = 0; i < 80 * hz; i++) {
        final t = i / hz;
        final moving = t < 30 || t >= 50;
        final bump = moving ? 2.5 * math.sin(2 * math.pi * 2.0 * t) : 0;
        d.addSample(t, (rnd.nextDouble() - .5) * .1, (rnd.nextDouble() - .5) * .1,
            9.81 + bump + (rnd.nextDouble() - .5) * .1);
      }
      final expected = 120.0; // 60 s of walking at 2 Hz
      expect((d.steps - expected).abs() / expected, lessThan(0.06),
          reason: 'got ${d.steps}');
    });
  });

  group('robustness', () {
    test('NaN and infinity samples are ignored', () {
      final d = StepDetector();
      expect(d.addSample(0, double.nan, 0, 9.8), isFalse);
      expect(d.addSample(0.02, 0, double.infinity, 9.8), isFalse);
      expect(d.steps, 0);
    });
    test('out-of-order timestamps are ignored', () {
      final d = StepDetector();
      d.addSample(1.0, 0, 0, 9.81);
      expect(d.addSample(0.5, 0, 0, 9.81), isFalse);
    });
    test('phone orientation does not matter (gravity on x axis)', () {
      final d = StepDetector();
      final rnd = math.Random(5);
      for (var i = 0; i < 60 * 50; i++) {
        final t = i / 50;
        final bump = 2.5 * math.sin(2 * math.pi * 1.8 * t);
        d.addSample(t, 9.81 + bump, (rnd.nextDouble() - .5) * .1,
            (rnd.nextDouble() - .5) * .1);
      }
      final expected = 60 * 1.8;
      expect((d.steps - expected).abs() / expected, lessThan(0.05),
          reason: 'got ${d.steps}');
    });
    test('irregular sample timing (jitter) still counts correctly', () {
      final d = StepDetector();
      final rnd = math.Random(9);
      var t = 0.0;
      while (t < 60) {
        t += 0.016 + rnd.nextDouble() * 0.008; // 16-24 ms
        d.addSample(t, 0, 0, 9.81 + 2.5 * math.sin(2 * math.pi * 1.9 * t));
      }
      final expected = 60 * 1.9;
      expect((d.steps - expected).abs() / expected, lessThan(0.06),
          reason: 'got ${d.steps}');
    });
    test('reset clears the count', () {
      final d = StepDetector();
      run(seconds: 20, stepHz: 2, amplitude: 3, det: d);
      expect(d.steps, greaterThan(0));
      d.reset();
      expect(d.steps, 0);
    });
  });
}
