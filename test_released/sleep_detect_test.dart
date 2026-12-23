import 'package:flutter_test/flutter_test.dart';
import 'package:nadavara/domain/sleep_detect.dart';

int at(int day, int h, [int m = 0]) => DateTime(2026, 12, day, h, m).millisecondsSinceEpoch;

/// Builds log lines the way the Android side writes them.
class Log {
  final lines = <String>[];
  Log start([int t = 0]) {
    lines.add('${t == 0 ? at(21, 8) : t},S,0');
    return this;
  }

  Log screenOn(int t) {
    lines.add('$t,1');
    return this;
  }

  Log screenOff(int t) {
    lines.add('$t,0');
    return this;
  }

  /// Phone used from [a] to [b].
  Log used(int a, int b) => screenOn(a).screenOff(b);
  Log steps(int t, int n) {
    lines.add('$t,P,$n');
    return this;
  }

  Log motion(int t, int pct) {
    lines.add('$t,M,$pct');
    return this;
  }

  Log light(int t, num lux) {
    lines.add('$t,L,$lux');
    return this;
  }

  Log stop(int t) {
    lines.add('$t,E');
    return this;
  }

  Log killedStart(int t, int prev) {
    lines.add('$t,S,1,$prev');
    return this;
  }
}

SleepSuggestion? run(Log l, {DateTime? now, SleepRules rules = const SleepRules()}) {
  final nowDt = now ?? DateTime(2026, 12, 22, 15);
  return detectSleep(
    signals: parseSignals(l.lines, nowMs: nowDt.millisecondsSinceEpoch),
    wakeDate: DateTime(2026, 12, 22),
    now: nowDt,
    rules: rules,
  );
}

Log normalNight() => Log()
    .start()
    .used(at(21, 22, 0), at(21, 23, 10)) // in bed with the phone
    .used(at(22, 6, 40), at(22, 6, 50)); // alarm, picks up the phone

void main() {
  group('a normal night', () {
    test('bed = screen off, wake = first use', () {
      final s = run(normalNight())!;
      expect(s.bed, DateTime(2026, 12, 21, 23, 10));
      expect(s.wake, DateTime(2026, 12, 22, 6, 40));
      expect(s.hours, closeTo(7.5, 0.01));
      expect(s.confidence, SleepConfidence.medium);
      expect(s.sources, ['Screen', 'Steps']);
    });

    test('wake is a steps burst instead of the screen', () {
      final l = Log().start().used(at(21, 22), at(21, 23, 30)).steps(at(22, 7, 5), 40);
      final s = run(l)!;
      expect(s.bed, DateTime(2026, 12, 21, 23, 30));
      expect(s.wake, DateTime(2026, 12, 22, 7, 3)); // burst covers the 2 min before
    });

    test('works across midnight into a late wake-up (sleeping in the morning)', () {
      final l = Log().start().used(at(22, 3, 0), at(22, 5, 30)).used(at(22, 12, 15), at(22, 12, 30));
      final s = run(l, now: DateTime(2026, 12, 22, 15))!;
      expect(s.bed, DateTime(2026, 12, 22, 5, 30));
      expect(s.wake, DateTime(2026, 12, 22, 12, 15));
    });
  });

  group('interruptions', () {
    test('a short screen peek (under 90 s) is ignored', () {
      final l = normalNight().used(at(22, 2, 0), at(22, 2, 1)); // 60 s notification
      final s = run(l)!;
      expect(s.bed, DateTime(2026, 12, 21, 23, 10));
      expect(s.wake, DateTime(2026, 12, 22, 6, 40));
    });

    test('a bathroom trip (steps) is bridged into one night', () {
      final l = normalNight().steps(at(22, 3, 10), 18);
      final s = run(l)!;
      expect(s.bed, DateTime(2026, 12, 21, 23, 10));
      expect(s.wake, DateTime(2026, 12, 22, 6, 40));
    });

    test('a 10 minute look at the phone at 3 am is bridged', () {
      final l = normalNight().used(at(22, 3, 0), at(22, 3, 10));
      final s = run(l)!;
      expect(s.bed, DateTime(2026, 12, 21, 23, 10));
      expect(s.wake, DateTime(2026, 12, 22, 6, 40));
    });

    test('an hour awake in the night splits it; the longer part wins', () {
      final l = normalNight().used(at(22, 2, 0), at(22, 3, 0));
      final s = run(l)!; // 23:10-02:00 = 2h50 (too short) ; 03:00-06:40 = 3h40
      expect(s.bed, DateTime(2026, 12, 22, 3, 0));
      expect(s.wake, DateTime(2026, 12, 22, 6, 40));
    });

    test('fewer than 10 steps does not count as awake', () {
      final l = normalNight().steps(at(22, 3, 10), 6);
      final s = run(l)!;
      expect(s.bed, DateTime(2026, 12, 21, 23, 10));
      expect(s.wake, DateTime(2026, 12, 22, 6, 40));
    });
  });

  group('no clear night', () {
    test('no data at all', () {
      expect(run(Log()), isNull);
    });

    test('still asleep: nothing after the quiet stretch yet', () {
      final l = Log().start().used(at(21, 22), at(21, 23, 10));
      expect(run(l, now: DateTime(2026, 12, 22, 5)), isNull);
    });

    test('quiet stretch under 3 hours is not a night', () {
      final l = Log()
          .start()
          .used(at(21, 22), at(21, 23, 30))
          .used(at(22, 2, 0), at(22, 2, 40)) // 40 min awake: too long to bridge
          .used(at(22, 4, 0), at(22, 5, 0));
      expect(run(l), isNull);
    });

    test('quiet stretch longer than 12 hours is rejected', () {
      final l = Log().start().used(at(21, 18, 0), at(21, 18, 10)).used(at(22, 12, 0), at(22, 12, 5));
      // 18:10 -> 12:00 = 17h50, too long to be one night
      expect(run(l), isNull);
    });

    test('app was not watching from the start of the window: bedtime unknown', () {
      final l = Log().start(at(21, 17)).used(at(22, 6, 40), at(22, 6, 50));
      expect(run(l), isNull);
    });
  });

  group('the phone was not watching', () {
    test('step counting switched off overnight is unknown, not sleep', () {
      final l = Log().start().used(at(21, 22), at(21, 23, 10)).stop(at(21, 23, 15));
      l.lines.add('${at(22, 6, 30)},S,0');
      l.used(at(22, 6, 40), at(22, 6, 50));
      expect(run(l), isNull);
    });

    test('app killed overnight (restart flagged) is unknown, not sleep', () {
      final l = Log()
          .start()
          .used(at(21, 22), at(21, 23, 10))
          .killedStart(at(22, 2, 5), at(21, 23, 10))
          .used(at(22, 6, 40), at(22, 6, 50));
      expect(run(l), isNull);
    });

    test('a clean stop that is still off now blocks the night', () {
      final l = Log().start().used(at(21, 22), at(21, 23, 10)).stop(at(21, 23, 20));
      expect(run(l), isNull);
    });

    test('a restart in the evening does not hurt a good night', () {
      final l = Log()
          .start()
          .stop(at(21, 19))
          .start(at(21, 19, 5)) // back on within minutes
          .used(at(21, 22), at(21, 23, 10))
          .used(at(22, 6, 40), at(22, 6, 50));
      final s = run(l)!;
      expect(s.bed, DateTime(2026, 12, 21, 23, 10));
    });
  });

  group('motion sensor', () {
    Log nightWithMotion({int bump = 5}) {
      final l = normalNight();
      for (var t = at(21, 23, 10); t < at(22, 6, 40); t += 5 * 60000) {
        l.motion(t, 0);
      }
      l.motion(at(22, 3, 0), bump);
      return l;
    }

    test('quiet motion data over the night gives high confidence', () {
      final s = run(nightWithMotion())!;
      expect(s.confidence, SleepConfidence.high);
      expect(s.sources, contains('Motion'));
    });

    test('turning over in bed (5 % moving) does not wake you', () {
      final s = run(nightWithMotion(bump: 12))!;
      expect(s.bed, DateTime(2026, 12, 21, 23, 10));
      expect(s.wake, DateTime(2026, 12, 22, 6, 40));
    });

    test('sustained movement (60 % of a bucket) counts as awake and is bridged', () {
      final s = run(nightWithMotion(bump: 60))!;
      expect(s.bed, DateTime(2026, 12, 21, 23, 10));
      expect(s.wake, DateTime(2026, 12, 22, 6, 40));
    });

    test('moving at 5 am for a long time (up and about) ends the night there', () {
      final l = Log().start().used(at(21, 22), at(21, 23, 10));
      for (var t = at(22, 5, 0); t < at(22, 6, 0); t += 5 * 60000) {
        l.motion(t, 70);
      }
      l.used(at(22, 6, 30), at(22, 6, 40));
      final s = run(l)!;
      expect(s.wake, DateTime(2026, 12, 22, 5, 0));
    });

    test('sparse motion data gives only medium confidence', () {
      final l = normalNight().motion(at(22, 1), 0).motion(at(22, 1, 5), 0);
      expect(run(l)!.confidence, SleepConfidence.medium);
    });
  });

  group('light sensor (support only)', () {
    test('a dark room is noted', () {
      final l = normalNight().light(at(22, 1), 0).light(at(22, 3), 1).light(at(22, 5), 2);
      final s = run(l)!;
      expect(s.darkRoom, true);
      expect(s.sources, contains('Light'));
    });

    test('a bright room never cancels the night (morning sun, phone out of pocket)', () {
      final l = normalNight().light(at(22, 1), 300).light(at(22, 3), 400).light(at(22, 5), 500);
      final s = run(l)!;
      expect(s.darkRoom, false);
      expect(s.bed, DateTime(2026, 12, 21, 23, 10));
      expect(s.wake, DateTime(2026, 12, 22, 6, 40));
    });

    test('no light data -> null', () {
      expect(run(normalNight())!.darkRoom, isNull);
    });
  });

  group('different lifestyles', () {
    test('night-shift worker sleeping 9 am - 4 pm is not detected (outside the window rules)', () {
      final l = Log().start().used(at(22, 8, 30), at(22, 9, 0)).used(at(22, 16, 0), at(22, 16, 10));
      // wake date 22 window ends 14:00 -> no wake evidence inside the window
      expect(run(l, now: DateTime(2026, 12, 22, 17)), isNull);
    });

    test('a nap in the afternoon alone is not a night', () {
      final l = Log().start().used(at(22, 12, 0), at(22, 12, 10)).used(at(22, 14, 30), at(22, 14, 40));
      expect(run(l, now: DateTime(2026, 12, 22, 15)), isNull);
    });

    test('screen left on all night means no sleep is claimed', () {
      final l = Log().start().screenOn(at(21, 21)).screenOff(at(22, 7));
      expect(run(l), isNull);
    });

    test('phone left charging with screen off all day and night: too long, rejected', () {
      final l = Log().start().used(at(21, 18, 30), at(21, 18, 40));
      expect(run(l, now: DateTime(2026, 12, 22, 15)), isNull);
    });
  });

  group('parsing is forgiving', () {
    test('bad lines are skipped and order does not matter', () {
      final lines = ['garbage', '', 'x,1', '${at(22, 6, 40)},1', '${at(22, 6, 50)},0', '${at(21, 23, 10)},0', '${at(21, 22)},1'];
      final s = parseSignals(lines, nowMs: at(22, 15));
      expect(s.screen.length, 4);
      expect(s.screen.first.$1, at(21, 22));
    });

    test('a stop with no start since yields an unknown interval up to now', () {
      final s = parseSignals(['${at(21, 23)},E'], nowMs: at(22, 8));
      expect(s.unknown, [(at(21, 23), at(22, 8))]);
    });

    test('negative or zero steps and out-of-range motion are handled', () {
      final s = parseSignals(['${at(22, 1)},P,0', '${at(22, 2)},P,-4', '${at(22, 3)},M,250'], nowMs: at(22, 15));
      expect(s.steps, isEmpty);
      expect(s.motion.single.$2, 100);
    });
  });

  test('exactly 3 hours of quiet counts, 2h59 does not', () {
    Log night(int mins) => Log()
        .start()
        .used(at(22, 1, 0) - 600000, at(22, 1, 0))
        .used(at(22, 1, 0) + mins * 60000, at(22, 1, 0) + mins * 60000 + 600000);
    expect(run(night(180)), isNotNull);
    expect(run(night(179)), isNull);
  });

  test('a short wake-up followed by an idle day is not joined into one huge sleep', () {
    final l = normalNight().used(at(22, 11, 55), at(22, 12, 10)); // phone idle 06:50-11:55
    final s = run(l)!;
    expect(s.bed, DateTime(2026, 12, 21, 23, 10));
    expect(s.wake, DateTime(2026, 12, 22, 6, 40));
  });

  test('a suggestion for the wrong day is not produced from last night\'s data', () {
    final nowDt = DateTime(2026, 12, 23, 15);
    final s = detectSleep(
      signals: parseSignals(normalNight().lines, nowMs: nowDt.millisecondsSinceEpoch),
      wakeDate: DateTime(2026, 12, 23),
      now: nowDt,
    );
    expect(s, isNull);
  });
}
