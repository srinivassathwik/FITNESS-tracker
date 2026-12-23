/// The offline coach. It answers only from the bundled library and the user's
/// own numbers. When it does not know, it says so.
library;

import '../knowledge/articles.dart';
import '../knowledge/foods.dart';
import 'health.dart';
import 'profile.dart';

class CoachReply {
  const CoachReply(this.text, this.sourceIds, {this.understood = true});
  final String text;
  final List<String> sourceIds;

  /// False when the question was not covered by the library.
  final bool understood;
}

const suggestedQuestions = <String>[
  'How many calories should I eat?',
  'How much protein do I need?',
  'How much protein is in paneer?',
  'Show me strength exercises at home',
  'How many steps should I walk?',
  'Make me a meal plan',
  'Make me a workout plan',
  'How much water should I drink?',
  'How much sleep do I need?',
  'How can I sleep better?',
  'What is my BMI?',
];

const _warningSigns = [
  'pain', 'chest pressure', 'chest tightness', 'heart attack', 'dizzy', 'dizziness', 'faint', 'fainted',
  'fainting', 'breathless', 'breathlessness', 'unconscious', 'bleeding', 'injury', 'injured', 'emergency',
];

bool _has(String q, String kw) {
  final pattern = RegExp('\\b${RegExp.escape(kw)}\\b');
  return pattern.hasMatch(q);
}

bool _any(String q, List<String> kws) => kws.any((k) => _has(q, k));

String _blockedText(DailyPlan plan) =>
    '${plan.notices.where((n) => n.blocksTarget).map((n) => n.message).join('\n\n')}\n\n'
    'You can still read the general articles in the Learn section.';

int _round10(num v) => (v / 10).round() * 10;

CoachReply askCoach(
  String question,
  UserProfile p, {
  required DateTime now,
  required num avgDailySteps,
}) {
  final q = question.toLowerCase().trim();
  if (q.isEmpty) {
    return const CoachReply('Type a question, or tap one of the suggestions.', [],
        understood: false);
  }
  final plan = buildDailyPlan(p, avgDailySteps: avgDailySteps, now: now);
  final age = p.ageOn(now);

  // Warning signs come before everything else, whoever the question is about.
  if (_any(q, _warningSigns)) {
    final a = _article('safety');
    return CoachReply(a.body, a.sourceIds);
  }
  // "calories in paneer", "protein in rajma": answered from the food table, but not
  // when the question is really about the person's own target or weight.
  if (_any(q, ['calorie', 'calories', 'kcal', 'protein', 'nutrition', 'nutritional', 'energy']) &&
      !_any(q, ['lose', 'loss', 'gain', 'burn', 'plan', 'should i', 'do i need'])) {
    final found = findFoods(q);
    if (found.isNotEmpty) {
      String g(double v) => v.toStringAsFixed(v == v.roundToDouble() ? 0 : 1);
      final lines = found
          .map((f) => '- ${f.name}: about ${f.kcal} kcal and ${g(f.protein)} g protein per 100 g'
              '${f.note.isEmpty ? '' : ' (${f.note})'}')
          .join('\n');
      return CoachReply(
        'Approximate typical values:\n$lines\n\n'
        'Real foods vary with the variety, how they are cooked and the brand. '
        'The packet label is more exact.',
        ['foods-approx'],
      );
    }
  }
  // Questions about someone who is pregnant, a child or an older adult must not get
  // the general adult answer or this person's own calorie target.
  for (final (id, extra) in [
    ('pregnancy-activity', 'Calorie and weight targets in this app are not meant for pregnancy or breastfeeding. '
        'Ask your doctor or midwife about food and weight.'),
    ('children-activity', 'Calorie and weight targets in this app are for adults. For a child\'s food or weight, '
        'ask a doctor.'),
    ('older-adults', ''),
  ]) {
    final a = _article(id);
    if (_any(q, a.keywords)) {
      if (id == 'children-activity' && _any(q, ['sleep', 'sleeping'])) {
        return const CoachReply(
            'My sleep advice is only for adults, and children need more sleep than adults. '
            'Please ask your child\'s doctor how much is right for their age.',
            [],
            understood: false);
      }
      return CoachReply(extra.isEmpty ? a.body : '${a.body}\n\n$extra', a.sourceIds);
    }
  }
  // "How do I ..." guides are more specific than the general answers below.
  for (final id in ['strength-home', 'warm-up', 'stretching', 'sleep-tips', 'fats-oils']) {
    final a = _article(id);
    if (_any(q, a.keywords)) return CoachReply(a.body, a.sourceIds);
  }
  if (_any(q, ['meal plan', 'diet plan', 'what to eat', 'what should i eat', 'food plan', 'menu'])) {
    if (plan.targetBlocked) return CoachReply(_blockedText(plan), []);
    final t = plan.calorieTarget!;
    final foodsList = proteinFoods(p.dietPref)
        .map((f) => '${f.name} (about ${f.protein.toStringAsFixed(f.protein == f.protein.roundToDouble() ? 0 : 1)} g protein per 100 g)')
        .join('\n- ');
    return CoachReply(
      'Daily target: about $t kcal and ${plan.proteinMinG}-${plan.proteinMaxG} g protein.\n\n'
      'Suggested split:\n'
      '- Breakfast: about ${_round10(t * 0.25)} kcal\n'
      '- Lunch: about ${_round10(t * 0.35)} kcal\n'
      '- Snack: about ${_round10(t * 0.10)} kcal\n'
      '- Dinner: about ${_round10(t * 0.30)} kcal\n\n'
      'Good protein foods for your ${_dietName(p.dietPref)} choice:\n- $foodsList\n\n'
      'Fill half your plate with vegetables, keep added salt under 5 g a day, '
      'and avoid sugary drinks. Food values are approximate.',
      ['icmr-dgi', 'icmr-rda', 'foods-approx'],
    );
  }
  if (_any(q, ['workout plan', 'exercise plan', 'routine', 'weekly plan', 'training plan'])) {
    return CoachReply(exercisePlanText(p, now, avgDailySteps), ['who-pa', 'icmr-dgi']);
  }
  if (_any(q, ['lose weight', 'weight loss', 'reduce weight', 'slim', 'burn fat', 'fat loss'])) {
    if (plan.targetBlocked) return CoachReply(_blockedText(plan), []);
    return CoachReply(
      'A gentle plan for you: eat about ${plan.calorieTarget} kcal a day '
      '(about 500 below what you use), which loses roughly 0.45 kg a week. '
      'Keep protein at ${plan.proteinMinG}-${plan.proteinMaxG} g, walk most days, '
      'and weigh yourself once a week at the same time. Never go below '
      '${p.sex == Sex.female ? 1200 : 1500} kcal a day, and see a doctor if you '
      'feel weak or dizzy.',
      ['mifflin', 'who-bmi', 'icmr-rda'],
    );
  }
  if (_any(q, ['gain weight', 'weight gain', 'bulk', 'bulking', 'put on weight'])) {
    if (plan.targetBlocked) return CoachReply(_blockedText(plan), []);
    return CoachReply(
      'A gentle plan for you: eat about ${plan.calorieTarget} kcal a day '
      '(about 300 above what you use), with ${plan.proteinMinG}-${plan.proteinMaxG} g '
      'protein, and do strength exercise 2-3 days a week so that the gain '
      'includes muscle. Add nuts, milk, curd and bananas for easy extra energy.',
      ['mifflin', 'icmr-rda'],
    );
  }
  if (_any(q, ['calorie', 'calories', 'kcal', 'bmr', 'tdee', 'energy'])) {
    if (plan.targetBlocked) return CoachReply(_blockedText(plan), []);
    return CoachReply(
      'Your resting energy is about ${plan.bmr.round()} kcal. With your recent '
      'activity (about ${avgDailySteps.round()} steps a day) you use about '
      '${plan.tdee.round()} kcal a day. Your target is about '
      '${plan.calorieTarget} kcal a day. This is an estimate and real needs '
      'differ by about 10% between people.',
      ['mifflin'],
    );
  }
  if (_has(q, 'protein') || _has(q, 'proteins')) {
    if (age < 18 || p.flags.chronicCondition || p.flags.pregnantOrBreastfeeding) {
      return CoachReply(
        'Protein needs change in growth, pregnancy and long-term illness, so '
        'please ask a doctor or dietitian for your amount.', ['icmr-rda'],
      );
    }
    return CoachReply(
      'For your weight of ${p.weightKg.toStringAsFixed(p.weightKg == p.weightKg.roundToDouble() ? 0 : 1)} kg, aim for '
      '${plan.proteinMinG}-${plan.proteinMaxG} g of protein a day. The '
      'ICMR-NIN allowance is 0.83 g per kg; 1.0-1.2 g per kg is common when '
      'losing weight or lifting. Get it from food rather than powders.',
      ['icmr-rda', 'icmr-dgi'],
    );
  }
  if (_any(q, ['water', 'hydration', 'hydrate', 'thirsty'])) {
    return CoachReply(
      'A common rule of thumb is about 35 ml per kg: about ${plan.waterMl} ml '
      'a day for you, from all drinks and food. Drink more in hot weather or '
      'when you exercise. Needs vary, and people with heart or kidney disease '
      'should follow their doctor.',
      [],
    );
  }
  if (_any(q, ['bmi', 'body mass index'])) {
    if (age < 18 || p.flags.pregnantOrBreastfeeding) {
      return const CoachReply(
        'The adult BMI ranges do not apply to teenagers or during pregnancy. '
        'A doctor can check your growth or weight properly.', ['who-bmi'],
      );
    }
    final b = plan.bmi;
    return CoachReply(
      'Your BMI is ${b.value.toStringAsFixed(1)}, which is ${_bmiName(b.cls)} '
      'by the WHO cut-offs for Asian adults (healthy range 18.5 to 22.9). BMI '
      'is only a screening number: it cannot tell muscle from fat.',
      ['who-bmi'],
    );
  }
  if (_any(q, ['steps', 'step', '10000', '10,000', 'walk', 'walking'])) {
    return CoachReply(_article('steps-target').body, _article('steps-target').sourceIds);
  }
  if (_any(q, ['sleep', 'sleeping', 'insomnia'])) {
    return CoachReply(_article('sleep').body, _article('sleep').sourceIds);
  }

  // Fallback: best matching article by keyword count.
  Article? best;
  var bestScore = 0;
  for (final a in articles) {
    var score = 0;
    for (final k in a.keywords) {
      if (_has(q, k)) score++;
    }
    if (score > bestScore) {
      bestScore = score;
      best = a;
    }
  }
  if (best != null) return CoachReply(best.body, best.sourceIds);

  return const CoachReply(
    'I do not have an answer to that in my offline library, so I will not '
    'guess. I can help with steps, exercise, sleep, calories, protein, water, '
    'BMI, salt and sugar, losing or gaining weight, and meal and workout '
    'plans. For medical questions please ask a doctor.',
    [],
    understood: false,
  );
}

Article _article(String id) => articles.firstWhere((a) => a.id == id);

String _bmiName(BmiClass c) => switch (c) {
      BmiClass.underweight => 'underweight',
      BmiClass.normal => 'in the healthy range',
      BmiClass.overweight => 'in the overweight range',
      BmiClass.obese => 'in the obese range',
    };

String _dietName(DietPref d) => switch (d) {
      DietPref.veg => 'vegetarian',
      DietPref.eggetarian => 'egg-eating vegetarian',
      DietPref.nonVeg => 'non-vegetarian',
    };

/// A simple week plan from WHO and ICMR-NIN advice.
String exercisePlanText(UserProfile p, DateTime now, num avgDailySteps) {
  final age = p.ageOn(now);
  if (age < 18 || p.flags.any) {
    return 'Because of your age or health situation, please ask your doctor '
        'what exercise is right for you. Gentle walking is usually fine, but '
        'a doctor should confirm how much.';
  }
  final beginner = avgDailySteps < 5000;
  final walk = beginner ? '15-20 minutes' : '30-45 minutes';
  final note = beginner
      ? 'Add 5 minutes to each walk every week until you reach 30 minutes.'
      : 'Keep a brisk pace where you can talk but not sing.';
  return 'Weekly plan:\n'
      '- Mon: brisk walk, $walk\n'
      '- Tue: strength, 20 minutes (squats, wall push-ups, step-ups, plank; 2 sets of 8-12)\n'
      '- Wed: brisk walk, $walk\n'
      '- Thu: easy walk or rest\n'
      '- Fri: strength, 20 minutes\n'
      '- Sat: longer walk, ${beginner ? '30' : '45-60'} minutes\n'
      '- Sun: rest\n\n'
      '$note This matches WHO advice of 150-300 minutes of moderate activity '
      'a week and muscle strengthening on 2 or more days. Stop and get '
      'medical help if you have chest pain, fainting or severe breathlessness.';
}
