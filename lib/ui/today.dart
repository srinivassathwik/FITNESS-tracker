import 'package:material_ui/material_ui.dart';

import '../data/controller.dart';
import '../domain/insights.dart';
import '../domain/sensor_usage.dart';
import '../domain/step_log.dart';
import '../platform/tracker.dart';
import 'common.dart';
import 'sensors_screen.dart';
import 'settings_screen.dart';
import 'theme.dart';
import 'widgets.dart';

class TodayScreen extends StatelessWidget {
  const TodayScreen({super.key, required this.c});
  final AppController c;

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final prof = c.profile;
    final now = c.now;
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 20,
        title: Row(children: [
          Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                  begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [p.heroA, p.heroB]),
            ),
            child: Text(
              prof == null || prof.name.trim().isEmpty ? 'N' : prof.name.trim().substring(0, 1).toUpperCase(),
              style: const TextStyle(color: Pal.onHero, fontSize: 18, fontWeight: FontWeight.w800),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(prof == null || prof.name.isEmpty ? 'Today' : 'Hello, ${prof.name}',
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 20)),
              Text(prettyDate(now),
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, letterSpacing: 0, color: p.muted)),
            ]),
          ),
        ]),
        toolbarHeight: 76,
        actions: [
          IconButton(
            tooltip: 'Settings',
            style: IconButton.styleFrom(backgroundColor: p.surface),
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => Navigator.push(
                context, MaterialPageRoute<void>(builder: (_) => SettingsScreen(c: c))),
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: c.sync,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
          children: [
            if (c.loadError != null) ...[
              ErrorCard(
                  title: 'Steps not updated',
                  message: '${c.loadError!} Your saved data is safe.',
                  actionLabel: 'Try again',
                  onAction: c.sync),
              const SizedBox(height: 14),
            ],
            if (c.oddDay case final d?) ...[
              Appear(key: ValueKey('odd $d'), child: _OddDayCard(c: c, date: d)),
              const SizedBox(height: 14),
            ],
            _TrackingCard(c: c),
            const SizedBox(height: 14),
            if (c.usageAlert case final a?) ...[
              Appear(child: _UsageAlertCard(c: c, a: a)),
              const SizedBox(height: 14),
            ],
            if (c.loading)
              const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator()))
            else ...[
              _RingCard(c: c),
              const SizedBox(height: 14),
              if (!c.hasAnyData) _FirstTimeCard(c: c) else ...[
                _WeekCard(c: c),
                const SizedBox(height: 14),
                _InsightCard(c: c),
              ],
              const SizedBox(height: 14),
              _AccuracyCard(c: c),
            ],
          ],
        ),
      ),
    );
  }
}

/// "Your sensors used more than you allow": names the sensor and opens the switches.
class _UsageAlertCard extends StatelessWidget {
  const _UsageAlertCard({required this.c, required this.a});
  final AppController c;
  final UsageAlert a;
  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final pct = (a.totalMah / typicalBatteryMah * 100).toStringAsFixed(1);
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.battery_alert_outlined, color: p.warn),
          const SizedBox(width: 10),
          Expanded(
            child: Text('Sensors are using more battery today',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: p.text)),
          ),
        ]),
        const SizedBox(height: 6),
        Text('About ${a.totalMah.toStringAsFixed(0)} mAh so far, roughly $pct% of a battery. '
            'Most of it is ${a.top.label}: ${a.top.mahToday.toStringAsFixed(0)} mAh. This is an estimate.',
            style: TextStyle(color: p.muted, height: 1.4)),
        const SizedBox(height: 10),
        Wrap(spacing: 8, children: [
          FilledButton(
            onPressed: () =>
                Navigator.push(context, MaterialPageRoute<void>(builder: (_) => SensorsScreen(c: c))),
            child: const Text('See sensors'),
          ),
          TextButton(onPressed: c.hideUsageAlert, child: const Text('Hide for today')),
        ]),
      ]),
    );
  }
}

/// Offers to correct a day with an impossible number of steps.
class _OddDayCard extends StatelessWidget {
  const _OddDayCard({required this.c, required this.date});
  final AppController c;
  final String date;

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final day = prettyDate(parseDateKey(date));
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.error_outline, color: p.warn),
          const SizedBox(width: 10),
          Expanded(
            child: Text('Wrong step count on $day',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: p.text)),
          ),
        ]),
        const SizedBox(height: 6),
        Text('${fmtInt(c.steps[date] ?? 0)} steps ${(c.steps[date] ?? 0) > 100000 ? 'is not possible' : 'looks too high'}. An older version of the app could count wrongly. '
            'This is fixed now, and you can correct that day.',
            style: TextStyle(color: p.muted, height: 1.4)),
        const SizedBox(height: 10),
        Wrap(spacing: 8, children: [
          FilledButton(
            onPressed: () => showDialog<void>(context: context, builder: (_) => _CorrectDay(c: c, date: date, day: day)),
            child: const Text('Correct it'),
          ),
          TextButton(onPressed: () => c.keepDay(date), child: const Text('Keep this number')),
        ]),
      ]),
    );
  }
}

class _CorrectDay extends StatefulWidget {
  const _CorrectDay({required this.c, required this.date, required this.day});
  final AppController c;
  final String date, day;
  @override
  State<_CorrectDay> createState() => _CorrectDayState();
}

class _CorrectDayState extends State<_CorrectDay> {
  final _n = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _n.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final v = int.tryParse(_n.text.trim().replaceAll(',', ''));
    if (v == null || v < 0 || v > 100000) {
      setState(() => _error = 'Enter a number from 0 to 100,000.');
      return;
    }
    await widget.c.correctDay(widget.date, v);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        backgroundColor: Pal.of(context).surface,
        title: Text('Steps on ${widget.day}'),
        content: TextField(
          controller: _n,
          autofocus: true,
          keyboardType: TextInputType.number,
          onChanged: (_) {
            if (_error != null) setState(() => _error = null);
          },
          onSubmitted: (_) => _save(),
          decoration: InputDecoration(
              labelText: 'Right number of steps',
              helperText: 'Not sure? Enter your best guess, or 0.',
              helperMaxLines: 2,
              errorText: _error),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(onPressed: _save, child: const Text('Save steps')),
        ],
      );
}

class _TrackingCard extends StatefulWidget {
  const _TrackingCard({required this.c});
  final AppController c;
  @override
  State<_TrackingCard> createState() => _TrackingCardState();
}

class _TrackingCardState extends State<_TrackingCard> {
  bool _busy = false;

  Future<void> _toggle(bool on) async {
    if (_busy) return;
    setState(() => _busy = true);
    final r = await widget.c.setTracking(on);
    if (!mounted) return;
    setState(() => _busy = false);
    if (on) await showStartResult(context, widget.c, r);
  }

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final c = widget.c;
    if (!c.hasStepSensor) {
      return ErrorCard(
        title: 'No step counter on this phone',
        message: 'This phone has no built-in step counter, so all-day counting is not possible. '
            'You can still record GPS workouts and use the coach.',
      );
    }
    final on = c.trackingOn;
    final actBlocked = c.perms['activity'] == Perm.blocked && !on;
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
                color: on ? p.accentSoft : p.line, borderRadius: BorderRadius.circular(16)),
            child: Icon(on ? Icons.directions_walk : Icons.pause, color: on ? p.accent : p.muted),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(on ? 'Counting steps' : 'Counting is off',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, letterSpacing: -0.2, color: p.text)),
              Text(on ? 'Works in the background' : 'Turn on to start counting',
                  style: TextStyle(color: p.muted, fontSize: 13.5)),
            ]),
          ),
          Semantics(
            label: 'Step counting',
            toggled: on,
            child: Switch(value: on, onChanged: _busy ? null : _toggle),
          ),
        ]),
        if (actBlocked) ...[
          const SizedBox(height: 10),
          Text('Physical activity permission is blocked. Tap the switch for help.',
              style: TextStyle(color: p.warn, fontSize: 13)),
        ],
        if (on && !c.batteryOk) ...[
          const SizedBox(height: 10),
          InkWell(
            onTap: () async {
              await c.tracker.requestBatteryUnrestricted();
              await c.refreshPermissions();
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(children: [
                Icon(Icons.battery_saver_outlined, size: 18, color: p.accent),
                const SizedBox(width: 8),
                Expanded(
                    child: Text('Some phones stop background apps. Tap to let NadavaRa keep counting.',
                        style: TextStyle(color: p.accent, fontSize: 13))),
              ]),
            ),
          ),
        ],
      ]),
    );
  }
}

class _RingCard extends StatelessWidget {
  const _RingCard({required this.c});
  final AppController c;

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final steps = c.todaySteps;
    final pct = c.goal == 0 ? 0.0 : steps / c.goal;
    final reached = steps >= c.goal;
    const soft = Color(0xCCFFFFFF);
    return Column(children: [
      Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 22),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(32),
          gradient: LinearGradient(
              begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [p.heroA, p.heroB]),
          boxShadow: const [BoxShadow(color: Color(0x330A4F4A), blurRadius: 30, offset: Offset(0, 14))],
        ),
        child: Column(children: [
          Semantics(
            label: '$steps steps of ${c.goal} goal',
            child: ProgressRing(
              progress: pct,
              size: 236,
              thickness: 0.06,
              color: Pal.onHero,
              track: const Color(0x33FFFFFF),
              child: Padding(
                padding: const EdgeInsets.all(34),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.directions_walk, color: soft, size: 22),
                    const SizedBox(height: 4),
                    Text(fmtInt(steps),
                        style: const TextStyle(
                            fontSize: 52, fontWeight: FontWeight.w800, letterSpacing: -1.5, color: Pal.onHero, height: 1)),
                    const SizedBox(height: 6),
                    Text('of ${fmtInt(c.goal)} steps',
                        style: const TextStyle(color: soft, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                      decoration: BoxDecoration(
                          color: const Color(0x2EFFFFFF), borderRadius: BorderRadius.circular(999)),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        if (reached) ...[
                          const Icon(Icons.check_circle, color: Pal.onHero, size: 16),
                          const SizedBox(width: 5),
                        ],
                        Text(reached ? 'Goal reached' : '${(pct * 100).floor()}%',
                            style: const TextStyle(color: Pal.onHero, fontWeight: FontWeight.w800, fontSize: 13)),
                      ]),
                    ),
                  ]),
                ),
              ),
            ),
          ),
        ]),
      ),
      const SizedBox(height: 12),
      Row(children: [
        Expanded(child: StatTile(icon: Icons.route_outlined, color: p.sky, value: c.todayDistanceKm.toStringAsFixed(2), unit: 'km')),
        const SizedBox(width: 10),
        Expanded(child: StatTile(icon: Icons.local_fire_department_outlined, color: p.amber, value: fmtInt(c.todayKcal), unit: 'kcal')),
        const SizedBox(width: 10),
        Expanded(child: StatTile(icon: Icons.timer_outlined, color: p.violet, value: '${c.todayActiveMinutes}', unit: 'active min')),
      ]),
    ]);
  }
}

class _FirstTimeCard extends StatelessWidget {
  const _FirstTimeCard({required this.c});
  final AppController c;
  @override
  Widget build(BuildContext context) {
    if (!c.trackingOn) {
      return EmptyCard(
        icon: Icons.directions_walk,
        title: 'No steps yet',
        message: 'Turn on counting above and carry your phone as usual. '
            'Your steps, charts and insights will appear here.',
      );
    }
    return const EmptyCard(
      icon: Icons.hourglass_empty,
      title: 'Waiting for your first steps',
      message: 'Counting is on. Walk a little with your phone; your first numbers show up within a few minutes. '
          'Pull down on this screen to refresh.',
    );
  }
}

class _WeekCard extends StatelessWidget {
  const _WeekCard({required this.c});
  final AppController c;
  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final now = c.now;
    final bars = <Bar>[];
    for (var i = 6; i >= 0; i--) {
      final d = DateTime(now.year, now.month, now.day - i);
      final v = c.steps[dateKey(d)] ?? 0;
      bars.add(Bar(dayInitials[d.weekday - 1], v.toDouble(), detail: '${prettyDate(d)}: ${fmtInt(v)} steps'));
    }
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Last 7 days', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, letterSpacing: -0.2, color: p.text)),
        const SizedBox(height: 10),
        BarChart(
          bars: bars,
          goal: c.goal.toDouble(),
          semanticsLabel: 'Bar chart of steps for the last 7 days',
        ),
      ]),
    );
  }
}

class _InsightCard extends StatelessWidget {
  const _InsightCard({required this.c});
  final AppController c;
  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final lines = <(IconData, String)>[];
    final s = c.streak;
    lines.add((Icons.local_fire_department_outlined,
        s == 0 ? 'No streak yet. Reach ${fmtInt(c.goal)} steps to start one.' : '$s-day streak. Keep it going!'));
    final ch = weekChangePercent(c.steps, c.now);
    if (ch != null) {
      lines.add((ch >= 0 ? Icons.trending_up : Icons.trending_down,
          ch == 0 ? 'Same pace as last week.' : '${ch.abs()}% ${ch > 0 ? 'more' : 'fewer'} steps a day than last week.'));
    }
    final plan = c.plan;
    if (plan != null && plan.targetBlocked == false && plan.calorieTarget != null) {
      lines.add((Icons.restaurant_outlined, 'Food target: about ${fmtInt(plan.calorieTarget!)} kcal today. See the Coach tab.'));
    }
    return AppCard(
      child: Column(children: [
        for (final l in lines)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(color: p.accentSoft, borderRadius: BorderRadius.circular(12)),
                child: Icon(l.$1, color: p.accent, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(child: Text(l.$2, style: TextStyle(color: p.text, height: 1.35))),
            ]),
          ),
      ]),
    );
  }
}

class _AccuracyCard extends StatelessWidget {
  const _AccuracyCard({required this.c});
  final AppController c;
  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final cf = c.confidence;
    final text = switch (cf) {
      Confidence.high => 'Accuracy: High. Your phone and the motion check agree.',
      Confidence.medium => 'Accuracy: Medium. Try the check again with the phone in your usual spot.',
      Confidence.low => 'Accuracy: Low. Counts may be off with the phone in this position.',
      null => 'Accuracy not checked yet. A one-minute walk tests how well your phone counts.',
    };
    final color = switch (cf) {
      Confidence.high => p.good,
      Confidence.medium => p.warn,
      Confidence.low => p.bad,
      null => p.muted,
    };
    return AppCard(
      onTap: () => Navigator.push(
          context, MaterialPageRoute<void>(builder: (_) => CalibrateScreen(c: c))),
      child: Row(children: [
        Icon(Icons.verified_outlined, color: color),
        const SizedBox(width: 12),
        Expanded(child: Text(text, style: TextStyle(color: p.text, height: 1.35))),
        Icon(Icons.chevron_right, color: p.muted),
      ]),
    );
  }
}
