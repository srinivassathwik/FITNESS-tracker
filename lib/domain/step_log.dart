/// Turns raw hardware step-counter snapshots into per-day step totals.
///
/// The phone's step counter is a number that only goes up until the phone
/// restarts. A background service saves (time, counter) snapshots; this code
/// works out how many steps happened in each local calendar day.
library;

class Snapshot {
  const Snapshot(this.tMs, this.counter);
  final int tMs;
  final int counter;

  @override
  bool operator ==(Object other) =>
      other is Snapshot && other.tMs == tMs && other.counter == counter;
  @override
  int get hashCode => Object.hash(tMs, counter);
  @override
  String toString() => 'Snapshot($tMs,$counter)';
}

class StepLogResult {
  StepLogResult(this.steps, this.activeSeconds, this.last, [this.allowance = 0]);
  final Map<String, int> steps;
  final Map<String, int> activeSeconds;

  /// Newest snapshot used; save it and pass it back as `previous` next time.
  final Snapshot? last;

  /// Steps that were possible but not seen yet; pass it back next time.
  final int allowance;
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

StepLogResult processSnapshots(List<Snapshot> input, Snapshot? previous, {int allowance = 0}) {
  final snaps = [...input]..sort((a, b) => a.tMs.compareTo(b.tMs));
  final steps = <String, int>{};
  final active = <String, int>{};
  var prev = previous;
  var spare = allowance < 0 ? 0 : allowance;

  for (final s in snaps) {
    if (s.counter < 0) continue;
    if (prev != null && s.tMs <= prev.tMs) continue; // duplicate / old
    if (prev == null) {
      prev = s; // first reading ever: starting point, no steps yet
      continue;
    }
    final gapMs = s.tMs - prev.tMs;
    final gapS = gapMs / 1000.0;
    var dc = s.counter - prev.counter;
    final rebooted = dc < 0;
    if (rebooted) {
      dc = s.counter; // counter restarted from 0 when the phone restarted
      spare = 0;
    } else {
      final cap = (maxStepsPerSecond * gapS).floor() + spare;
      if (dc > cap) dc = cap; // impossible rate: sensor glitch, clamp
      spare = cap - dc > maxAllowance ? maxAllowance : cap - dc;
    }
    _allocate(prev.tMs, s.tMs, dc, steps);
    if (!rebooted &&
        gapS <= maxActiveGapSeconds &&
        dc / gapS >= activeStepsPerSecond) {
      _allocate(prev.tMs, s.tMs, gapS.round(), active);
    }
    prev = s;
  }
  return StepLogResult(steps, active, prev, spare);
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
