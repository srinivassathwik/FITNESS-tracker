/// Turns raw hardware step-counter snapshots into per-day step totals.
///
/// The phone's step counter is a number that only goes up until the phone
/// restarts. A background service saves (time, counter) snapshots; this code
/// works out how many steps happened in each local calendar day.
library;

class Snapshot {
  const Snapshot(this.tMs, this.counter, [this.boot, this.upMs]);
  final int tMs;
  final int counter;

  /// Android's start number. It also rises when only Android restarts, so it is never
  /// enough on its own. Null in readings from before 1.1.4.
  final int? boot;

  /// Milliseconds the phone had been switched on. Only a real restart sets it back, and
  /// changing the clock does not touch it. Null in readings from before 1.1.4.
  final int? upMs;

  @override
  bool operator ==(Object other) =>
      other is Snapshot && other.tMs == tMs && other.counter == counter && other.boot == boot && other.upMs == upMs;
  @override
  int get hashCode => Object.hash(tMs, counter, boot, upMs);
  @override
  String toString() => 'Snapshot($tMs,$counter)';
}

class StepLogResult {
  StepLogResult(this.steps, this.activeSeconds, this.last, [this.allowance = 0, this.low, this.seenTo = 0, this.trace = const [], this.before, this.addedSince = 0]);
  final Map<String, int> steps;
  final Map<String, int> activeSeconds;

  /// Newest snapshot used; save it and pass it back as `previous` next time.
  final Snapshot? last;

  /// Steps that were possible but not seen yet; pass it back next time.
  final int allowance;

  /// A lower number that is being watched, see [lowerForGoodMs].
  final Snapshot? low;

  /// Time of the newest reading looked at, whether it was used or ignored.
  final int seenTo;

  /// One short line per reading with what was done, for the step report.
  final List<String> trace;

  /// The reading before a restart that could not be proven, and the steps added since.
  /// If the counter comes back to that height, there was no restart after all.
  final Snapshot? before;
  final int addedSince;
}

String two(int n) => n.toString().padLeft(2, '0');

String dateKey(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${two(d.month)}-${two(d.day)}';

DateTime parseDateKey(String k) {
  final p = k.split('-');
  return DateTime(int.parse(p[0]), int.parse(p[1]), int.parse(p[2]));
}

/// No human takes more than this many steps a second (fast sprint is ~4).
const double maxStepsPerSecond = 6.0;

/// A step rate of at least one step a second counts as "active" time.
const double activeStepsPerSecond = 1.0;

/// Gaps longer than this are not counted as active time (phone was idle).
const int maxActiveGapSeconds = 300;

/// Unused possible steps are remembered for up to two hours. A sleeping phone hands
/// over a whole walk at once, right after repeating its old number; without this those
/// steps would look too fast to be real.
final int maxAllowance = (maxStepsPerSecond * 2 * 3600).floor();

/// A lower number without a phone restart is a sensor hiccup and is ignored. Only when
/// it stays lower for this long, and climbs again at walking speed, did the counter
/// really start over.
const int lowerForGoodMs = 10 * 60 * 1000;

/// Two readings are on the same run of the phone when their switched-on time moved
/// as much as the clock did. The clock may be corrected a little in between: more is
/// allowed when Android's start number is not there to help.
const int _clockSlackMs = 30 * 1000, _clockSlackUnknownMs = 5 * 60 * 1000;

/// Readings dated further ahead than this come from a wrongly set clock.
const int _futureMs = 26 * 3600 * 1000;

bool _restarted(Snapshot a, Snapshot b) {
  final au = a.upMs, bu = b.upMs;
  if (au != null && bu != null) {
    if (bu < au) return true;
    if (a.boot != null && a.boot == b.boot) return false;
    final slack = a.boot != null && b.boot != null ? _clockSlackMs : _clockSlackUnknownMs;
    return ((bu - au) - (b.tMs - a.tMs)).abs() > slack;
  }
  if (au != null || bu != null) return false; // cannot be known: see lowerForGoodMs
  // Two readings from before 1.1.4: only a number that dropped by more than half and
  // could really have been walked since counts as a restart.
  return b.counter > 0 && b.counter * 2 < a.counter && b.counter <= maxStepsPerSecond * (b.tMs - a.tMs) / 1000;
}

/// Time between two readings of the same run, from the clock that cannot be changed.
int _between(Snapshot a, Snapshot b) =>
    a.upMs != null && b.upMs != null ? b.upMs! - a.upMs! : b.tMs - a.tMs;

/// The most steps anyone could take in [seconds]: 6 a second, but not for hours on
/// end. 43,200 is more than a marathon.
int _most(double seconds) {
  if (seconds <= 0) return 0;
  final byRate = (maxStepsPerSecond * seconds).floor();
  final byDay = maxAllowance * (1 + seconds ~/ 86400);
  return byRate < byDay ? byRate : byDay;
}

/// Works through [input], going on from [previous] and the other things remembered
/// from last time. [nowMs] is used to recognise readings from a wrongly set clock.
StepLogResult processSnapshots(List<Snapshot> input, Snapshot? previous,
    {int allowance = 0, Snapshot? low, Snapshot? before, int addedSince = 0, int? nowMs}) {
  final snaps = [...input];
  // Readings with a switched-on time arrive in the right order, whatever the clock says.
  if (snaps.any((s) => s.upMs == null)) snaps.sort((a, b) => a.tMs.compareTo(b.tMs));
  final steps = <String, int>{};
  final active = <String, int>{};
  var prev = previous;
  var spare = allowance < 0 ? 0 : allowance;
  var lower = low;
  var high = before;
  var added = addedSince;
  var seenTo = 0;
  final trace = <String>[];
  void note(Snapshot s, String what) => trace.add('${s.tMs},${s.counter},${s.boot ?? '-'},${s.upMs ?? '-'},$what');
  bool ahead(int t) => nowMs != null && t > nowMs + _futureMs;

  for (var s in snaps) {
    if (s.tMs > seenTo) seenTo = s.tMs;
    if (s.counter < 0) continue;
    if (ahead(s.tMs)) s = Snapshot(nowMs!, s.counter, s.boot, s.upMs);
    if (prev == null) {
      prev = s; // first reading ever: starting point, no steps yet
      note(s, 'start');
      continue;
    }
    final rebooted = _restarted(prev, s);
    if (!rebooted && _between(prev, s) <= 0) {
      if (!ahead(prev.tMs)) continue; // duplicate / old
      prev = s; // the last reading was dated in the future: start again from here
      note(s, 'start after clock change');
      continue;
    }
    if (!rebooted && s.counter < prev.counter) {
      // Lower without a restart. Never add the counter itself: it holds every step
      // since the phone was switched on.
      final w = lower;
      final climbed = w == null ? 0 : s.counter - w.counter;
      final waited = w == null ? 0 : _between(w, s);
      if (w == null || climbed < 0 || waited < 0 || climbed > _most(waited / 1000)) {
        lower = s;
        note(s, 'lower');
        continue;
      }
      if (climbed == 0 || waited < lowerForGoodMs) {
        note(s, 'lower');
        continue;
      }
      if (high == null) {
        high = prev;
        added = 0;
      }
      prev = w; // it stayed lower and climbs: the counter started over there
      spare = 0;
      note(w, 'counter started over');
    }
    lower = null;

    final int gapMs;
    int dc;
    if (rebooted) {
      final byClock = s.tMs - prev.tMs, up = s.upMs;
      // Not longer than the phone has been on, nor than since the last reading.
      gapMs = up == null ? byClock : (byClock > 0 && byClock < up ? byClock : up);
      final most = _most(gapMs / 1000.0);
      dc = s.counter > most ? most : s.counter; // counts from 0 since the restart
      spare = most - dc;
      high = up == null ? prev : null; // without a switched-on time it is only likely
      added = 0;
    } else {
      gapMs = _between(prev, s);
      dc = s.counter - prev.counter;
      final h = high;
      if (h != null && s.counter >= h.counter) {
        // Back at the old height: it was a hiccup, so count on from before it.
        dc = s.counter - h.counter - added;
        if (dc < 0) dc = 0;
        high = null;
        added = 0;
      }
      final cap = _most(gapMs / 1000.0) + spare;
      // Versions before 1.1.4 could save a zero that was not real as a starting point.
      if (prev.counter == 0 && (dc > cap || dc > 5000)) {
        prev = s;
        spare = 0;
        note(s, 'start after false zero');
        continue;
      }
      if (dc > cap) dc = cap; // impossible rate: sensor glitch, clamp
      spare = cap - dc;
    }
    if (spare > maxAllowance) spare = maxAllowance;
    if (high != null) added += dc;

    final gapS = gapMs / 1000.0;
    _allocate(s.tMs - gapMs, s.tMs, dc, steps);
    if (!rebooted && gapS > 0 && gapS <= maxActiveGapSeconds && dc / gapS >= activeStepsPerSecond) {
      _allocate(s.tMs - gapMs, s.tMs, gapS.round(), active);
    }
    prev = s;
    note(s, rebooted ? '+$dc phone restarted' : '+$dc');
  }
  return StepLogResult(steps, active, prev, spare, lower, seenTo, trace, high, added);
}

/// Adds [amount] to the days between [fromMs] and [toMs], split in proportion
/// to the time spent in each local day (so midnight is handled correctly).
void _allocate(int fromMs, int toMs, int amount, Map<String, int> into) {
  if (amount <= 0) return;
  final from = DateTime.fromMillisecondsSinceEpoch(fromMs);
  final to = DateTime.fromMillisecondsSinceEpoch(toMs);
  if (dateKey(from) == dateKey(to)) {
    into.update(dateKey(from), (v) => v + amount, ifAbsent: () => amount);
    return;
  }
  final total = toMs - fromMs;
  var cursor = from;
  var left = amount;
  while (dateKey(cursor) != dateKey(to)) {
    final nextMidnight = DateTime(cursor.year, cursor.month, cursor.day + 1);
    final part = ((nextMidnight.millisecondsSinceEpoch -
                cursor.millisecondsSinceEpoch) *
            amount /
            total)
        .round();
    final take = part > left ? left : part;
    if (take > 0) {
      into.update(dateKey(cursor), (v) => v + take, ifAbsent: () => take);
    }
    left -= take;
    cursor = nextMidnight;
  }
  if (left > 0) {
    into.update(dateKey(to), (v) => v + left, ifAbsent: () => left);
  }
}
