import 'package:material_ui/material_ui.dart';

import '../data/controller.dart';
import '../domain/insights.dart';
import '../domain/step_log.dart';
import 'common.dart';
import 'theme.dart';
import 'widgets.dart';

class SleepScreen extends StatelessWidget {
  const SleepScreen({super.key, required this.c});
  final AppController c;

  Future<void> _log(BuildContext context) async {
    final now = c.now;
    final bed = await showTimePicker(
        context: context, initialTime: const TimeOfDay(hour: 23, minute: 0), helpText: 'Went to bed at');
    if (bed == null || !context.mounted) return;
    final wake = await showTimePicker(
        context: context, initialTime: const TimeOfDay(hour: 6, minute: 30), helpText: 'Woke up at');
    if (wake == null || !context.mounted) return;
    var bedDt = DateTime(now.year, now.month, now.day, bed.hour, bed.minute);
    final wakeDt = DateTime(now.year, now.month, now.day, wake.hour, wake.minute);
    if (!bedDt.isBefore(wakeDt)) bedDt = bedDt.subtract(const Duration(days: 1));
    try {
      await c.addSleep(bedDt, wakeDt);
      if (context.mounted) toast(context, 'Sleep saved.');
    } on ArgumentError {
      if (context.mounted) {
        toast(context, 'That sleep time does not look right. It must be between 1 and 16 hours.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final now = c.now;
    final byDate = {for (final s in c.sleep) s.date: s};
    final bars = <Bar>[];
    for (var i = 6; i >= 0; i--) {
      final d = DateTime(now.year, now.month, now.day - i);
      final s = byDate[dateKey(d)];
      bars.add(Bar(dayInitials[d.weekday - 1], s?.hours ?? 0,
          detail: s == null ? '${prettyDate(d)}: not logged' : '${prettyDate(d)}: ${s.hours.toStringAsFixed(1)} h'));
    }
    final logged = bars.where((b) => b.value > 0).toList();
    final avg = logged.isEmpty ? null : logged.map((b) => b.value).reduce((a, b) => a + b) / logged.length;
    final r = c.readinessToday;
    return Scaffold(
      appBar: AppBar(title: const Text('Sleep')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          if (r != null) _ReadinessCard(r: r) else
            EmptyCard(
              icon: Icons.bedtime_outlined,
              title: c.sleep.isEmpty ? 'Log your first night' : 'How did you sleep last night?',
              message: 'Add when you went to bed and woke up. NadavaRa then shows a readiness score for today. '
                  'A phone cannot measure sleep by itself, so you enter it.',
              actionLabel: 'Log last night',
              onAction: () => _log(context),
            ),
          if (r != null) ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                  onPressed: () => _log(context),
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  label: const Text('Change last night')),
            ),
          ],
          const SizedBox(height: 8),
          if (c.sleep.isNotEmpty)
            AppCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Last 7 nights', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, letterSpacing: -0.2, color: p.text)),
                const SizedBox(height: 10),
                BarChart(
                  bars: bars,
                  goal: 7,
                  goalLabel: 'Aim',
                  color: p.violet,
                  unit: ' h',
                  semanticsLabel: 'Bar chart of hours slept, last 7 nights',
                ),
                const SizedBox(height: 10),
                Text(avg == null ? '' : 'Average: ${avg.toStringAsFixed(1)} hours. Adults should aim for 7 or more.',
                    style: TextStyle(color: p.muted)),
              ]),
            ),
        ],
      ),
    );
  }
}

class _ReadinessCard extends StatelessWidget {
  const _ReadinessCard({required this.r});
  final Readiness r;
  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final (label, msg, color) = switch (r.level) {
      ReadinessLevel.good => ('Good to go', 'You slept well and yesterday was not too heavy. A normal day is fine.', p.good),
      ReadinessLevel.easy => ('Take it easy', 'Go for a lighter day: an easy walk instead of a hard workout.', p.warn),
      ReadinessLevel.rest => ('Rest today', 'Your body needs rest. Keep movement gentle and sleep earlier tonight.', p.bad),
    };
    return AppCard(
      child: Row(children: [
        ProgressRing(
          progress: r.score / 100,
          size: 100,
          color: color,
          track: color.withValues(alpha: 0.18),
          thickness: 0.1,
          child: Text('${r.score}', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: p.text)),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Readiness', style: TextStyle(color: p.muted)),
            Text(label, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: color)),
            const SizedBox(height: 4),
            Text(msg, style: TextStyle(color: p.text, height: 1.35)),
            const SizedBox(height: 4),
            Text('60% sleep, 40% yesterday\'s activity.', style: TextStyle(color: p.muted, fontSize: 12)),
          ]),
        ),
      ]),
    );
  }
}
