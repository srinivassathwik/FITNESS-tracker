/// Guesses when the person slept from signals the phone already has.
///
/// It only ever SUGGESTS. Nothing is saved until the person taps Accept.
///
/// Signals (all from the phone, nothing leaves it):
/// * screen  : on/off events. A screen-on shorter than 90 s is a peek, ignored.
/// * steps   : bursts of walking. 10 or more steps in a reading = awake.
/// * motion  : share of a 5-minute bucket the phone was moving. 20 % or more = awake.
/// * light   : support only. Never used to say "awake" or "asleep": the phone may
///             be in a pocket, under a pillow, or in morning sun.
/// * service gaps: when step counting was off or the app was killed, the phone
///             was not watching. That time is UNKNOWN and is never counted as sleep.
library;

import 'dart:math' as math;

const _min = 60 * 1000;
const _hour = 60 * _min;

/// Tunables in one place (tested).
class SleepRules {
  const SleepRules({
    this.minSleepMs = 3 * _hour,
    this.maxSleepMs = 12 * _hour,
    this.peekMs = 90 * 1000,
    this.stepBurst = 10,
    this.motionPct = 20,
    this.bridgeMs = 20 * _min,
    this.windowStartHour = 18,
    this.windowEndHour = 14,
  });
  final int minSleepMs, maxSleepMs, peekMs, stepBurst, motionPct, bridgeMs;
  final int windowStartHour, windowEndHour;
}

enum SleepConfidence { medium, high }

class SleepSuggestion {
  const SleepSuggestion({
    required this.bed,
    required this.wake,
    required this.confidence,
    required this.sources,
    required this.darkRoom,
  });
  final DateTime bed, wake;
  final SleepConfidence confidence;

  /// Which signals had data during the night: Screen, Steps, Motion, Light.
  final List<String> sources;

  /// true = the light sensor saw a dark room (supporting note only),
  /// false = bright, null = light sensor had no data.
  final bool? darkRoom;

  double get hours => wake.difference(bed).inMinutes / 60.0;
}

/// One parsed signal log.
class SleepSignals {
  const SleepSignals({
    this.screen = const [],
    this.steps = const [],
    this.motion = const [],
    this.light = const [],
    this.unknown = const [],
  });

  /// (timeMs, on)
  final List<(int, bool)> screen;

  /// (timeMs, stepsSincePreviousReading)
  final List<(int, int)> steps;

  /// (bucketStartMs, percentMoving 0..100)
  final List<(int, int)> motion;

  /// (timeMs, lux)
  final List<(int, double)> light;

  /// (fromMs, toMs): the phone was not watching.
  final List<(int, int)> unknown;
}

/// Parses the lines the Android side writes. Bad lines are skipped.
///
/// Formats:  `t,0` screen off · `t,1` screen on · `t,P,steps` · `t,M,pct`
/// · `t,L,lux` · `t,S,0` service start · `t,S,1,prevT` start after being killed
/// · `t,E` clean stop.
SleepSignals parseSignals(List<String> lines, {required int nowMs}) {
  final screen = <(int, bool)>[];
  final steps = <(int, int)>[];
  final motion = <(int, int)>[];
  final light = <(int, double)>[];
  final unknown = <(int, int)>[];
  final rows = <List<String>>[];
  for (final l in lines) {
    final a = l.split(',');
    if (a.length < 2 || int.tryParse(a[0]) == null) continue;
    rows.add(a);
  }
  rows.sort((x, y) => int.parse(x[0]).compareTo(int.parse(y[0])));
  int? lastStop; // time of the last clean stop with no start after it
  for (final a in rows) {
    final t = int.parse(a[0]);
    final k = a[1];
    switch (k) {
      case '1':
        screen.add((t, true));
      case '0':
        screen.add((t, false));
      case 'P':
        final n = a.length > 2 ? int.tryParse(a[2]) : null;
        if (n != null && n > 0) steps.add((t, n));
      case 'M':
        final n = a.length > 2 ? int.tryParse(a[2]) : null;
        if (n != null) motion.add((t, n.clamp(0, 100)));
      case 'L':
        final v = a.length > 2 ? double.tryParse(a[2]) : null;
        if (v != null && v >= 0) light.add((t, v));
      case 'S':
        if (lastStop != null) {
          unknown.add((lastStop, t)); // tracking was off in between
          lastStop = null;
        } else if (a.length > 3 && a[2] == '1') {
          final prev = int.tryParse(a[3]);
          if (prev != null && prev < t) unknown.add((prev, t)); // killed
        }
      case 'E':
        lastStop = t;
        screen.add((t, false)); // nobody is watching the screen from here
    }
  }
  if (lastStop != null && lastStop < nowMs) unknown.add((lastStop, nowMs));
  return SleepSignals(screen: screen, steps: steps, motion: motion, light: light, unknown: unknown);
}

class _Iv {
  _Iv(this.s, this.e, this.unknown);
  int s, e;
  final bool unknown;
}

/// Looks for the night that ends on [wakeDate] (its window runs from 18:00 the
/// day before to 14:00 that day). Returns null when there is no clear night.
SleepSuggestion? detectSleep({
  required SleepSignals signals,
  required DateTime wakeDate,
  required DateTime now,
  SleepRules rules = const SleepRules(),
}) {
  final w0 = DateTime(wakeDate.year, wakeDate.month, wakeDate.day - 1, rules.windowStartHour)
      .millisecondsSinceEpoch;
  final w1End = DateTime(wakeDate.year, wakeDate.month, wakeDate.day, rules.windowEndHour)
      .millisecondsSinceEpoch;
  final nowMs = now.millisecondsSinceEpoch;
  final w1 = math.min(w1End, nowMs);
  if (w1 <= w0) return null;
  final dayStart = DateTime(wakeDate.year, wakeDate.month, wakeDate.day).millisecondsSinceEpoch;

  final awake = <_Iv>[];

  // Screen: build on-intervals from all events (state before the window counts).
  var on = false;
  var onSince = 0;
  for (final (t, isOn) in signals.screen) {
    if (isOn && !on) {
      on = true;
      onSince = t;
    } else if (!isOn && on) {
      on = false;
      if (t - onSince >= rules.peekMs) awake.add(_Iv(onSince, t, false));
    }
  }
  // A screen that is on right now means awake, even just after waking up.
  if (on && (w1 == nowMs ? w1 > onSince : w1 - onSince >= rules.peekMs)) awake.add(_Iv(onSince, w1, false));

  for (final (t, n) in signals.steps) {
    if (n >= rules.stepBurst) awake.add(_Iv(t - 2 * _min, t, false));
  }
  for (final (t, pct) in signals.motion) {
    if (pct >= rules.motionPct) awake.add(_Iv(t, t + 5 * _min, false));
  }
  for (final (a, b) in signals.unknown) {
    awake.add(_Iv(a, b, true));
  }

  // Clip to the window, drop empties, sort.
  final iv = <_Iv>[];
  for (final x in awake) {
    final s = math.max(x.s, w0);
    final e = math.min(x.e, w1);
    if (e > s || (x.e == x.s && s >= w0 && s <= w1)) iv.add(_Iv(s, math.max(e, s), x.unknown));
  }
  iv.sort((a, b) => a.s.compareTo(b.s));

  // Merge overlaps. An unknown piece stays unknown if it overlaps anything.
  final merged = <_Iv>[];
  for (final x in iv) {
    if (merged.isNotEmpty && x.s <= merged.last.e) {
      final m = merged.last;
      merged[merged.length - 1] = _Iv(m.s, math.max(m.e, x.e), m.unknown || x.unknown);
    } else {
      merged.add(_Iv(x.s, x.e, x.unknown));
    }
  }

  // Quiet gaps between awake pieces, with the awake piece before and after.
  final gaps = <({int s, int e, _Iv? before, _Iv? after})>[];
  var cursor = w0;
  _Iv? prev;
  for (final m in merged) {
    if (m.s > cursor) gaps.add((s: cursor, e: m.s, before: prev, after: m));
    cursor = math.max(cursor, m.e);
    prev = m;
  }
  if (w1 > cursor) gaps.add((s: cursor, e: w1, before: prev, after: null));
  if (gaps.isEmpty) return null;

  // Join gaps separated by a short, known awake piece (bathroom trip, a look at
  // the phone). Never join across unknown time.
  final groups = <List<({int s, int e, _Iv? before, _Iv? after})>>[];
  for (final g in gaps) {
    if (groups.isNotEmpty) {
      final last = groups.last.last;
      final between = last.after;
      if (between != null &&
          !between.unknown &&
          identical(between, g.before) &&
          between.e - between.s <= rules.bridgeMs) {
        groups.last.add(g);
        continue;
      }
    }
    groups.add([g]);
  }

  // Every stretch of joined gaps is a possible night. The first and last gap of the
  // stretch must be bounded by real evidence (someone awake, known time).
  ({int bed, int wake, int quiet})? best;
  for (final grp in groups) {
    for (var i = 0; i < grp.length; i++) {
      for (var j = i; j < grp.length; j++) {
        final first = grp[i];
        final last = grp[j];
        var quiet = 0;
        for (var k = i; k <= j; k++) {
          quiet += grp[k].e - grp[k].s;
        }
        if (quiet < rules.minSleepMs) continue;
        if (last.after == null || last.after!.unknown) continue; // not woken yet / unknown
        if (first.before == null) continue; // quiet since the window opened: bedtime unknown
        if (first.before!.unknown) continue;
        if (last.e - first.s > rules.maxSleepMs) continue;
        if (last.e < dayStart) continue; // woke the evening before: belongs to another day
        if (best == null || quiet > best.quiet) {
          best = (bed: first.s, wake: last.e, quiet: quiet);
        }
      }
    }
  }
  if (best == null) return null;

  final bed = best.bed, wake = best.wake;
  bool inside(int t) => t >= bed && t <= wake;
  final hasMotion = signals.motion.any((m) => inside(m.$1));
  final dark = _darkRoom(signals.light, bed, wake);

  // Motion data over most of the night = high confidence.
  var motionBuckets = 0;
  for (final m in signals.motion) {
    if (inside(m.$1)) motionBuckets++;
  }
  final expected = math.max(1, (wake - bed) ~/ (5 * _min));
  final high = hasMotion && motionBuckets * 2 >= expected;

  return SleepSuggestion(
    bed: DateTime.fromMillisecondsSinceEpoch(bed),
    wake: DateTime.fromMillisecondsSinceEpoch(wake),
    confidence: high ? SleepConfidence.high : SleepConfidence.medium,
    sources: [
      'Screen',
      'Steps',
      if (hasMotion) 'Motion',
      if (dark != null) 'Light',
    ],
    darkRoom: dark,
  );
}

/// Was it dark for most of the night? The light sensor only reports changes, so each
/// reading holds until the next one. Null when there is no usable reading.
bool? _darkRoom(List<(int, double)> light, int bed, int wake) {
  double? lux;
  var from = bed;
  var known = 0, dark = 0;
  void close(int to) {
    final v = lux;
    if (v == null || to <= from) return;
    known += to - from;
    if (v < 10) dark += to - from;
  }

  for (final (t, v) in light) {
    if (t < bed - 3 * 60 * _min) continue; // too old to say anything about this night
    if (t > wake) break;
    if (t > bed) {
      close(t);
      from = t;
    }
    lux = v;
  }
  close(wake);
  return known == 0 ? null : dark * 2 > known;
}
