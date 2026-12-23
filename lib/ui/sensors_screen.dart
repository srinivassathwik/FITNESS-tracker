import 'package:material_ui/material_ui.dart';

import '../data/controller.dart';
import '../domain/sensor_usage.dart';
import 'common.dart';
import 'theme.dart';
import 'widgets.dart';

/// What each sensor is used for, in plain words, so people can judge whether
/// they need it. Shown under every switch.
const sensorRole = {
  'steps': (
    'Counts your steps and walking time',
    'If off, steps are not counted and sleep times are not suggested. Workouts, weight and the coach still work.'
  ),
  'screen': (
    'Helps guess when you went to bed and woke up',
    'Only notes the time, never what you did. If off, sleep times are not suggested.'
  ),
  'motion': (
    'Helps sleep detection see if you were lying still',
    'It does not count your daily steps. Those come from the step counter. Off is fine if you do not need sleep detection.'
  ),
  'light': (
    'Notes whether the room was dark while you slept',
    'A small hint only. It never decides your sleep on its own, so a bright room or a morning sleep is fine.'
  ),
  'gps': (
    'Maps your route and distance during a workout',
    'Runs only while you record a workout. If off, workouts save time and steps without a route.'
  ),
};

/// Switches for every sensor, what each one is for, and an estimate of its battery use.
class SensorsScreen extends StatefulWidget {
  const SensorsScreen({super.key, required this.c});
  final AppController c;
  @override
  State<SensorsScreen> createState() => _SensorsScreenState();
}

class _SensorsScreenState extends State<SensorsScreen> {
  UsageSummary? _u;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final u = await widget.c.loadUsage();
      if (mounted) setState(() { _u = u; _failed = false; });
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  /// Screen, motion and light only run while sleep detection does.
  bool get _sleepRuns => widget.c.trackingOn && (widget.c.sense['sleep'] ?? false);

  /// Motion and light only help when the screen signal is there.
  bool get _hintsRun => _sleepRuns && (widget.c.sense['screen'] ?? false);

  bool _isOn(String n) => switch (n) {
        'steps' => widget.c.trackingOn,
        'gps' => widget.c.sense['gps'] ?? true,
        'screen' => _hintsRun,
        _ => _hintsRun && (widget.c.sense[n] ?? false),
      };

  Future<void> _flip(String n, bool v) async {
    if (n == 'steps') {
      final r = await widget.c.setTracking(v);
      if (v && mounted) await showStartResult(context, widget.c, r);
    } else {
      await widget.c.setSense(n, v);
    }
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final c = widget.c;
    final u = _u;
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) => Scaffold(
        appBar: AppBar(title: const Text('Sensors and battery')),
        body: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 32), children: [
          Text(
            'Each sensor does one job. Switch off the ones you do not need. Everything stays on this phone.',
            style: TextStyle(color: p.muted, height: 1.4),
          ),
          const SizedBox(height: 14),
          _usageCard(p, u),
          if (u != null && !_failed) ...[
            const SizedBox(height: 10),
            _rankCard(p, u),
          ],
          const SizedBox(height: 10),
          _limitCard(p),
          const SizedBox(height: 8),
          SectionTitle('Sleep detection'),
          AppCard(
            padding: EdgeInsets.zero,
            child: SwitchListTile(
              title: const Text('Suggest my sleep times'),
              subtitle: const Text(
                  'Uses the signals below to suggest when you slept. You always confirm before anything is saved.'),
              value: _sleepRuns,
              onChanged: c.trackingOn ? (v) => _flip('sleep', v) : null,
            ),
          ),
          if (!c.trackingOn)
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
              child: Text('Turn on step counting first. The app can only watch the night while it is counting.',
                  style: TextStyle(color: p.muted, fontSize: 13)),
            ),
          const SizedBox(height: 8),
          SectionTitle('Sensors'),
          for (final n in sensorNames) ...[
            _sensorCard(p, n, u),
            const SizedBox(height: 10),
          ],
          Text(
            'Battery numbers are estimates: hours a sensor is on times the power the phone says it uses. '
            'For GPS a typical 30 mA is assumed, and motion includes a small allowance for waking the phone. '
            'Android does not give an exact figure per sensor.',
            style: TextStyle(color: p.muted, fontSize: 12, height: 1.4),
          ),
        ]),
      ),
    );
  }

  Widget _usageCard(Pal p, UsageSummary? u) {
    if (_failed) {
      return EmptyCard(
        icon: Icons.battery_unknown_outlined,
        title: 'Battery use not available',
        message: 'Could not read the sensor numbers. The switches below still work.',
        actionLabel: 'Try again',
        onAction: _load,
      );
    }
    if (u == null) {
      return const AppCard(child: SizedBox(height: 120, child: Center(child: CircularProgressIndicator())));
    }
    final now = widget.c.now;
    final bars = <Bar>[
      for (final (d, mah) in u.dayTotals)
        Bar(dayInitials[d.weekday - 1], mah, detail: '${prettyDate(d)}: about ${mah.toStringAsFixed(1)} mAh'),
    ];
    final pct = u.todayPercentOfBattery;
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Estimated use today', style: TextStyle(color: p.muted)),
        const SizedBox(height: 2),
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text(u.todayTotal.toStringAsFixed(1),
              style: TextStyle(fontSize: 34, fontWeight: FontWeight.w800, letterSpacing: -0.5, color: p.text)),
          const SizedBox(width: 6),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text('mAh  (about ${pct < 0.1 ? '<0.1' : pct.toStringAsFixed(1)}% of a battery)',
                  style: TextStyle(color: p.muted)),
            ),
          ),
        ]),
        const SizedBox(height: 10),
        BarChart(
          bars: bars,
          color: p.amber,
          unit: ' mAh',
          height: 130,
          semanticsLabel: 'Bar chart of estimated sensor battery use, last 7 days',
        ),
        const SizedBox(height: 6),
        Text('Last 7 days, all sensors together. Today is ${prettyDate(now)}.',
            style: TextStyle(color: p.muted, fontSize: 12)),
      ]),
    );
  }

  /// When to warn on the Today screen.
  Widget _limitCard(Pal p) {
    final c = widget.c;
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Battery alert',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, letterSpacing: -0.2, color: p.text)),
        const SizedBox(height: 2),
        Text('Show a warning on the Today screen when all sensors together use more than this share of a battery in a day.',
            style: TextStyle(color: p.muted, fontSize: 13, height: 1.35)),
        const SizedBox(height: 8),
        Wrap(spacing: 8, children: [
          for (final e in usageLimits.entries)
            ChoiceChip(
              label: Text(e.value),
              selected: c.usageLimit == e.key,
              onSelected: (_) => c.setUsageLimit(e.key),
            ),
        ]),
      ]),
    );
  }

  /// Which sensor uses the most: one bar per sensor, biggest first.
  Widget _rankCard(Pal p, UsageSummary u) {
    final rows = [...u.rows.where((r) => r.present)]..sort((a, b) => b.mahWeek.compareTo(a.mahWeek));
    final top = rows.isEmpty ? 0.0 : rows.first.mahWeek;
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Which sensor uses the most',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, letterSpacing: -0.2, color: p.text)),
        const SizedBox(height: 2),
        Text(top <= 0 ? 'Nothing measured yet. Check again after a day of use.' : 'Last 7 days, biggest first',
            style: TextStyle(color: p.muted, fontSize: 13)),
        if (top > 0)
          for (final r in rows)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: MergeSemantics(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(child: Text(r.label, style: TextStyle(color: p.text, fontWeight: FontWeight.w600))),
                    Text('${r.mahWeek.toStringAsFixed(1)} mAh', style: TextStyle(color: p.muted)),
                  ]),
                  const SizedBox(height: 6),
                  ExcludeSemantics(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                          value: (r.mahWeek / top).clamp(0.0, 1.0), minHeight: 10, color: p.amber, backgroundColor: p.line),
                    ),
                  ),
                ]),
              ),
            ),
      ]),
    );
  }

  Widget _sensorCard(Pal p, String n, UsageSummary? u) {
    final row = u?.rows.where((r) => r.name == n).firstOrNull;
    final present = row?.present ?? true;
    final (job, note) = sensorRole[n]!;
    final level = row?.level;
    final color = switch (level) {
      UseLevel.high => p.bad,
      UseLevel.medium => p.warn,
      _ => p.good,
    };
    final canSwitch = present && switch (n) {
          'gps' => !widget.c.gpsRecording,
          'steps' => widget.c.hasStepSensor,
          'screen' => _sleepRuns,
          _ => _hintsRun,
        };
    final on = _isOn(n);
    return AppCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Text(sensorLabels[n]!, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: p.text)),
          ),
          Semantics(
            label: sensorLabels[n],
            child: Switch(value: on && present, onChanged: canSwitch ? (v) => _flip(n, v) : null),
          ),
        ]),
        Padding(
          padding: const EdgeInsets.only(right: 8),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(job, style: TextStyle(color: p.text, fontWeight: FontWeight.w600)),
            const SizedBox(height: 2),
            Text(n == 'gps' && widget.c.gpsRecording ? 'Recording a workout now. Finish it to switch GPS off.' : note,
                style: TextStyle(color: p.muted, fontSize: 13, height: 1.35)),
            const SizedBox(height: 10),
            if (!present)
              Text('This phone does not have this sensor.', style: TextStyle(color: p.muted, fontSize: 13))
            else if (row != null)
              Row(children: [
                Icon(Icons.battery_5_bar_outlined, size: 18, color: color),
                const SizedBox(width: 6),
                Expanded(
                  child: Text.rich(
                    TextSpan(children: [
                      TextSpan(
                          text: '${levelLabel(row.level)} use today',
                          style: TextStyle(color: p.text, fontWeight: FontWeight.w700)),
                      TextSpan(text: ': ${row.mahToday.toStringAsFixed(1)} mAh in ${row.hoursToday.toStringAsFixed(1)} h'),
                    ]),
                    style: TextStyle(color: p.muted, fontSize: 13),
                  ),
                ),
              ]),
          ]),
        ),
      ]),
    );
  }
}
