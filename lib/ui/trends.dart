import 'package:material_ui/material_ui.dart';

import '../data/controller.dart';
import '../domain/insights.dart';
import '../domain/step_log.dart';
import 'common.dart';
import 'theme.dart';
import 'widgets.dart';

class TrendsScreen extends StatefulWidget {
  const TrendsScreen({super.key, required this.c});
  final AppController c;
  @override
  State<TrendsScreen> createState() => _TrendsScreenState();
}

enum _Range { week, month, year }

class _TrendsScreenState extends State<TrendsScreen> {
  _Range range = _Range.week;

  AppController get c => widget.c;

  List<Bar> _bars() {
    final now = c.now;
    final out = <Bar>[];
    switch (range) {
      case _Range.week:
        for (var i = 6; i >= 0; i--) {
          final d = DateTime(now.year, now.month, now.day - i);
          final v = c.steps[dateKey(d)] ?? 0;
          out.add(Bar(dayInitials[d.weekday - 1], v.toDouble(), detail: '${prettyDate(d)}: ${fmtInt(v)} steps'));
        }
      case _Range.month:
        for (var i = 29; i >= 0; i--) {
          final d = DateTime(now.year, now.month, now.day - i);
          final v = c.steps[dateKey(d)] ?? 0;
          out.add(Bar('${d.day}', v.toDouble(), detail: '${prettyDate(d)}: ${fmtInt(v)} steps'));
        }
      case _Range.year:
        for (var i = 11; i >= 0; i--) {
          final m = DateTime(now.year, now.month - i, 1);
          var total = 0, days = 0;
          final last = DateTime(m.year, m.month + 1, 0).day;
          for (var d = 1; d <= last; d++) {
            final v = c.steps[dateKey(DateTime(m.year, m.month, d))];
            if (v != null && v > 0) {
              total += v;
              days++;
            }
          }
          final avg = days == 0 ? 0 : (total / days).round();
          out.add(Bar(monthShort[m.month - 1].substring(0, 1), avg.toDouble(),
              detail: '${monthShort[m.month - 1]} ${m.year}: ${fmtInt(avg)} steps a day on average'));
        }
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final bars = _bars();
    final vals = bars.map((b) => b.value).where((v) => v > 0).toList();
    final avg = vals.isEmpty ? 0 : (vals.reduce((a, b) => a + b) / vals.length).round();
    final best = vals.isEmpty ? 0 : vals.reduce((a, b) => a > b ? a : b).round();
    final total = range == _Range.year ? null : vals.fold<double>(0, (a, b) => a + b).round();
    final goalDays = range == _Range.year ? null : vals.where((v) => v >= c.goal).length;

    return Scaffold(
      appBar: AppBar(title: const Text('Trends')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          SegmentedButton<_Range>(
            segments: const [
              ButtonSegment(value: _Range.week, label: Text('7 days')),
              ButtonSegment(value: _Range.month, label: Text('30 days')),
              ButtonSegment(value: _Range.year, label: Text('Year')),
            ],
            selected: {range},
            onSelectionChanged: (s) => setState(() => range = s.first),
          ),
          const SizedBox(height: 14),
          if (!c.hasAnyData)
            const EmptyCard(
              icon: Icons.bar_chart,
              title: 'Your trends will show here',
              message: 'Once you have a day or two of steps, you will see charts, averages and personal insights. '
                  'Everything stays free.',
            )
          else ...[
            AppCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(
                    range == _Range.year ? 'Average steps a day, by month' : 'Steps a day',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: p.text)),
                const SizedBox(height: 10),
                BarChart(
                  key: ValueKey(range),
                  bars: bars,
                  goal: c.goal.toDouble(),
                  height: 200,
                  labelEvery: range == _Range.month ? 5 : 1,
                  semanticsLabel: 'Bar chart of steps, ${range.name}',
                ),
                if (range != _Range.week)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text('Tap a bar to see its number.', style: TextStyle(color: p.muted, fontSize: 12)),
                  ),
              ]),
            ),
            const SizedBox(height: 12),
            IntrinsicHeight(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Expanded(child: _Tile(label: 'Average', value: fmtInt(avg), unit: 'steps/day', icon: Icons.speed_outlined, color: p.sky)),
              const SizedBox(width: 12),
              Expanded(child: _Tile(label: range == _Range.year ? 'Best month' : 'Best day', value: fmtInt(best), unit: 'steps', icon: Icons.emoji_events_outlined, color: p.amber)),
            ])),
            if (total != null) ...[
              const SizedBox(height: 12),
              IntrinsicHeight(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Expanded(child: _Tile(label: 'Total', value: fmtInt(total), unit: 'steps', icon: Icons.functions, color: p.violet)),
                const SizedBox(width: 12),
                Expanded(child: _Tile(label: 'Goal reached', value: '$goalDays', unit: 'days', icon: Icons.flag_outlined, color: p.accent)),
              ])),
            ],
            const SizedBox(height: 12),
            _Insights(c: c),
          ],
        ],
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({required this.label, required this.value, required this.unit, required this.icon, required this.color});
  final String label, value, unit;
  final IconData icon;
  final Color color;
  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(color: color.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(10)),
            child: Icon(icon, color: color, size: 17),
          ),
          const SizedBox(width: 8),
          Expanded(child: Text(label, style: TextStyle(color: p.muted, fontWeight: FontWeight.w600))),
        ]),
        const SizedBox(height: 10),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(value,
              style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800, letterSpacing: -0.6, color: p.text, height: 1.1)),
        ),
        Text(unit, style: TextStyle(color: p.muted, fontSize: 12, fontWeight: FontWeight.w600)),
      ]),
    );
  }
}

class _Insights extends StatelessWidget {
  const _Insights({required this.c});
  final AppController c;
  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final items = <Widget>[];
    final ch = weekChangePercent(c.steps, c.now);
    if (ch != null) {
      items.add(_row(p, ch >= 0 ? Icons.trending_up : Icons.trending_down,
          ch == 0 ? 'You are walking the same as last week.' : 'You walked ${ch.abs()}% ${ch > 0 ? 'more' : 'less'} per day than last week.'));
    }
    final bd = bestWeekday(c.steps, c.now);
    if (bd != null) items.add(_row(p, Icons.calendar_today_outlined, '${weekdayNames[bd - 1]} is your most active day.'));
    final sg = c.suggestedGoal;
    if (sg != null && sg != c.goal) {
      items.add(Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(children: [
          Icon(Icons.flag_outlined, color: p.accent),
          const SizedBox(width: 12),
          Expanded(child: Text('A goal of ${fmtInt(sg)} fits your last 4 weeks.', style: TextStyle(color: p.text))),
          TextButton(onPressed: () => c.setGoal(sg), child: const Text('Use it')),
        ]),
      ));
    }
    items.add(_row(p, Icons.local_fire_department_outlined, 'Best streak: ${c.bestStreak} days. Current: ${c.streak}.'));
    if (items.length == 1 && c.steps.length < 7) {
      items.add(_row(p, Icons.hourglass_empty, 'More insights unlock after about a week of data.'));
    }
    return AppCard(child: Column(children: items));
  }

  Widget _row(Pal p, IconData i, String t) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(color: p.accentSoft, borderRadius: BorderRadius.circular(12)),
            child: Icon(i, color: p.accent, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(child: Text(t, style: TextStyle(color: p.text, height: 1.35, fontWeight: FontWeight.w500))),
        ]),
      );
}
