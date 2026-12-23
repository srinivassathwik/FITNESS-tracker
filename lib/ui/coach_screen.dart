import 'package:material_ui/material_ui.dart';

import '../data/controller.dart';
import '../domain/coach.dart';
import '../domain/health.dart';
import '../knowledge/articles.dart';
import '../knowledge/foods.dart';
import '../knowledge/sources.dart';
import 'theme.dart';
import 'widgets.dart';

class CoachScreen extends StatefulWidget {
  const CoachScreen({super.key, required this.c});
  final AppController c;
  @override
  State<CoachScreen> createState() => _CoachScreenState();
}

class _Turn {
  _Turn(this.q, this.a);
  final String q;
  final CoachReply a;
  final key = GlobalKey(); // lets the screen move to this answer
}

class _CoachScreenState extends State<CoachScreen> with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 2, vsync: this);
  final _input = TextEditingController();
  final _turns = <_Turn>[];

  AppController get c => widget.c;

  @override
  void dispose() {
    _tabs.dispose();
    _input.dispose();
    super.dispose();
  }

  void _ask(String q) {
    final text = q.trim();
    if (text.isEmpty) return;
    final turn = _Turn(text, c.ask(text));
    setState(() {
      _turns.add(turn);
      _input.clear();
    });
    FocusScope.of(context).unfocus();
    _showTurn(turn);
  }

  /// Moves the new question to the top of the screen with its answer right below,
  /// so nobody has to scroll to find out whether they were answered.
  void _showTurn(_Turn turn) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = turn.key.currentContext;
      if (!mounted || ctx == null) return;
      final still = MediaQuery.of(context).disableAnimations;
      Scrollable.ensureVisible(ctx,
          duration: still ? Duration.zero : const Duration(milliseconds: 200), curve: Curves.easeOutCubic);
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Coach'),
        bottom: TabBar(
          controller: _tabs,
          labelColor: p.accent,
          unselectedLabelColor: p.muted,
          indicatorColor: p.accent,
          tabs: const [Tab(text: 'Ask'), Tab(text: 'Learn')],
        ),
      ),
      body: TabBarView(controller: _tabs, children: [_ask_(p), _learn(p)]),
    );
  }

  Widget _ask_(Pal p) {
    final plan = c.plan;
    return Column(children: [
      Expanded(
        // Not a lazy list: every answer must exist so the screen can move to it.
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (plan == null)
              const EmptyCard(
                  icon: Icons.person_outline,
                  title: 'Set up your profile',
                  message: 'The coach needs your height, weight and age to give answers that fit you.')
            else
              _PlanCard(plan: plan, c: c),
            const SizedBox(height: 16),
            if (_turns.isEmpty) ...[
              Text('Ask a question', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: p.text)),
              const SizedBox(height: 4),
              Text('Tap one below, or type your own at the bottom. '
                  'Answers come from the offline library and your own numbers. No internet is used.',
                  style: TextStyle(color: p.muted, fontSize: 13, height: 1.4)),
              const SizedBox(height: 10),
              Wrap(spacing: 8, children: [
                for (final q in suggestedQuestions)
                  ActionChip(label: Text(q), onPressed: () => _ask(q)),
              ]),
            ],
            for (final t in _turns)
              Semantics(key: t.key, liveRegion: t == _turns.last, child: Appear(child: _TurnView(turn: t))),
          ]),
        ),
      ),
      _askBar(p),
    ]);
  }

  /// Always visible at the bottom: the next suggestions and the question box.
  Widget _askBar(Pal p) {
    final asked = {for (final t in _turns) t.q};
    final next = suggestedQuestions.where((q) => !asked.contains(q)).toList();
    return Container(
      decoration: BoxDecoration(color: p.surface, border: Border(top: BorderSide(color: p.line))),
      padding: const EdgeInsets.fromLTRB(0, 10, 0, 10),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        if (_turns.isNotEmpty && next.isNotEmpty) ...[
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(children: [
              for (final q in next)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ActionChip(label: Text(q), onPressed: () => _ask(q)),
                ),
            ]),
          ),
          const SizedBox(height: 8),
        ],
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(children: [
            Expanded(
              child: TextField(
                controller: _input,
                textInputAction: TextInputAction.send,
                onSubmitted: _ask,
                decoration: const InputDecoration(hintText: 'Type your question', labelText: 'Your question'),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filled(
              tooltip: 'Ask',
              onPressed: () => _ask(_input.text),
              icon: const Icon(Icons.send),
            ),
          ]),
        ),
      ]),
    );
  }

  Widget _learn(Pal p) {
    return ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 24), children: [
      for (final a in articles)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: AppCard(
            padding: EdgeInsets.zero,
            child: Theme(
              data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                tilePadding: const EdgeInsets.symmetric(horizontal: 16),
                childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                title: Text(a.title, style: TextStyle(fontWeight: FontWeight.w700, color: p.text)),
                expandedCrossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(a.body, style: TextStyle(color: p.text, height: 1.45)),
                  _Sources(ids: a.sourceIds),
                ],
              ),
            ),
          ),
        ),
      AppCard(
        padding: EdgeInsets.zero,
        child: Theme(
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            tilePadding: const EdgeInsets.symmetric(horizontal: 16),
            childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            title: Text('Food values (per 100 g)', style: TextStyle(fontWeight: FontWeight.w700, color: p.text)),
            expandedCrossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final f in foods)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(children: [
                    Expanded(child: Text(f.name, style: TextStyle(color: p.text))),
                    Text('${f.kcal} kcal · ${f.protein.toStringAsFixed(1)} g protein', style: TextStyle(color: p.muted)),
                  ]),
                ),
              _Sources(ids: const ['foods-approx']),
            ],
          ),
        ),
      ),
      const SizedBox(height: 12),
      Text('NadavaRa gives general information. It is not a medical device and does not replace a doctor or dietitian.',
          style: TextStyle(color: p.muted, fontSize: 12, height: 1.4)),
    ]);
  }
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({required this.plan, required this.c});
  final DailyPlan plan;
  final AppController c;
  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final b = plan.bmi;
    final teen = (c.profile?.ageOn(c.now) ?? 30) < 18;
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Your daily plan', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: p.text)),
        const SizedBox(height: 10),
        if (plan.targetBlocked)
          for (final n in plan.notices.where((n) => n.blocksTarget))
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(Icons.health_and_safety_outlined, color: p.warn),
                const SizedBox(width: 10),
                Expanded(child: Text(n.message, style: TextStyle(color: p.text, height: 1.4))),
              ]),
            )
        else
          Wrap(spacing: 10, runSpacing: 10, children: [
            _Chip(label: 'Calories', value: '${fmtInt(plan.calorieTarget!)} kcal'),
            _Chip(label: 'Protein', value: '${plan.proteinMinG}-${plan.proteinMaxG} g'),
            _Chip(label: 'Water', value: '${(plan.waterMl / 1000).toStringAsFixed(1)} L'),
          ]),
        if (!teen && !(c.profile?.flags.pregnantOrBreastfeeding ?? false)) ...[
          const SizedBox(height: 10),
          Text('BMI ${b.value.toStringAsFixed(1)}: ${_bmi(b.cls)}', style: TextStyle(color: p.muted)),
        ],
      ]),
    );
  }

  String _bmi(BmiClass c) => switch (c) {
        BmiClass.underweight => 'underweight',
        BmiClass.normal => 'healthy range',
        BmiClass.overweight => 'overweight range',
        BmiClass.obese => 'obese range',
      };
}

class _Chip extends StatelessWidget {
  const _Chip({required this.label, required this.value});
  final String label, value;
  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(color: p.accentSoft, borderRadius: BorderRadius.circular(14)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: TextStyle(color: p.muted, fontSize: 12)),
        Text(value, style: TextStyle(color: p.text, fontWeight: FontWeight.w800, fontSize: 18)),
      ]),
    );
  }
}

class _TurnView extends StatelessWidget {
  const _TurnView({required this.turn});
  final _Turn turn;
  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Align(
          alignment: Alignment.centerRight,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(color: p.accent, borderRadius: BorderRadius.circular(16)),
            child: Text(turn.q, style: TextStyle(color: p.onAccent)),
          ),
        ),
        const SizedBox(height: 6),
        AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(turn.a.text, style: TextStyle(color: p.text, height: 1.45)),
            _Sources(ids: turn.a.sourceIds),
          ]),
        ),
      ]),
    );
  }
}

class _Sources extends StatelessWidget {
  const _Sources({required this.ids});
  final List<String> ids;
  @override
  Widget build(BuildContext context) {
    if (ids.isEmpty) return const SizedBox.shrink();
    final p = Pal.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Sources', style: TextStyle(color: p.muted, fontSize: 12, fontWeight: FontWeight.w700)),
        for (final id in ids)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(sources[id]?.title ?? id, style: TextStyle(color: p.muted, fontSize: 12, height: 1.35)),
          ),
      ]),
    );
  }
}
