/// Accelerometer step detector used for calibration, accuracy checks and
/// workouts. All-day counting uses the phone's hardware step counter instead.
///
/// Pipeline: magnitude -> high-pass 0.3 Hz (removes gravity) -> low-pass 3 Hz
/// (removes jitter) -> adaptive threshold -> peak with 0.25-2.0 s spacing ->
/// a step only counts once 8 valid steps happen in a row (rejects shaking).
library;

import 'dart:math' as math;

class StepDetector {
  StepDetector({
    this.minRun = 8,
    this.minIntervalS = 0.25,
    this.maxIntervalS = 2.0,
    this.thresholdSigma = 0.6,
    this.minAbsThreshold = 0.6,
  });

  final int minRun;
  final double minIntervalS;
  final double maxIntervalS;
  final double thresholdSigma;

  /// Floor (m/s^2) so that sensor noise on a resting phone never counts.
  final double minAbsThreshold;

  int _confirmed = 0;
  int _run = 0;
  double? _lastCandidateT;
  double? _lastT;
  int _tooClose = 0; // peaks closer than minIntervalS in the current window
  int _validInWindow = 0;

  double _lowGravity = 0; // 0.3 Hz low-pass = gravity estimate
  double _smooth = 0; // 3 Hz low-pass of the high-passed signal
  double _var = 0; // running variance of the smoothed signal
  bool _primed = false;

  double _p2 = 0, _p1 = 0; // previous two smoothed values
  double _t1 = 0; // time of _p1
  int _seen = 0;

  /// Steps counted so far.
  int get steps => _confirmed;

  /// Steps seen in the current run that are not yet confirmed.
  int get pendingSteps => _confirmed >= 0 && _run < minRun ? _run : 0;

  void reset() {
    _confirmed = 0;
    _run = 0;
    _lastCandidateT = null;
    _lastT = null;
    _tooClose = 0;
    _validInWindow = 0;
    _primed = false;
    _seen = 0;
    _lowGravity = _smooth = _var = _p1 = _p2 = _t1 = 0;
  }

  static double _alpha(double dt, double cutoffHz) {
    final rc = 1 / (2 * math.pi * cutoffHz);
    return dt / (rc + dt);
  }

  /// Feed one accelerometer sample. [tSeconds] must increase. Returns true when
  /// the step total changed.
  bool addSample(double tSeconds, double x, double y, double z) {
    if (!x.isFinite || !y.isFinite || !z.isFinite || !tSeconds.isFinite) {
      return false; // ignore bad sensor data instead of crashing
    }
    final last = _lastT;
    if (last != null && tSeconds <= last) return false; // out-of-order sample
    final dt = last == null ? 0.02 : math.min(tSeconds - last, 0.5);
    _lastT = tSeconds;

    final mag = math.sqrt(x * x + y * y + z * z);
    if (!_primed) {
      _lowGravity = mag;
      _primed = true;
    }
    _lowGravity += _alpha(dt, 0.3) * (mag - _lowGravity);
    final hp = mag - _lowGravity;
    _smooth += _alpha(dt, 3.0) * (hp - _smooth);
    _var += _alpha(dt, 0.35) * (_smooth * _smooth - _var);

    final cur = _smooth;
    var changed = false;
    _seen++;
    if (_seen >= 3) {
      // _p1 is a peak if it is higher than both neighbours.
      final isPeak = _p1 > _p2 && _p1 >= cur;
      final thr = math.max(minAbsThreshold, thresholdSigma * math.sqrt(_var));
      if (isPeak && _p1 > thr) {
        changed = _onPeak(_t1);
      }
    }
    _p2 = _p1;
    _p1 = cur;
    _t1 = tSeconds;
    return changed;
  }

  bool _onPeak(double t) {
    final lastC = _lastCandidateT;
    if (lastC == null) {
      _lastCandidateT = t;
      _run = 1;
      return false;
    }
    final gap = t - lastC;
    if (gap < minIntervalS) {
      // Too close to be one footfall. A couple of these are normal jitter, but
      // repeated ones mean fast shaking, so the run starts over.
      _tooClose++;
      if (_tooClose >= 3) {
        _run = 0;
        _tooClose = 0;
        _validInWindow = 0;
        _lastCandidateT = null;
      }
      return false;
    }
    _lastCandidateT = t;
    if (gap > maxIntervalS) {
      _run = 1; // pause: start a new run
      _tooClose = 0;
      _validInWindow = 0;
      return false;
    }
    _validInWindow++;
    if (_validInWindow >= 8) {
      _validInWindow = 0;
      _tooClose = 0; // jitter is forgiven once 8 clean steps have passed
    }
    _run++;
    if (_run == minRun) {
      _confirmed += minRun;
      return true;
    }
    if (_run > minRun) {
      _confirmed += 1;
      return true;
    }
    return false;
  }
}
