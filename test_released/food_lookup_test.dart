import 'package:flutter_test/flutter_test.dart';
import 'package:nadavara/domain/coach.dart';
import 'package:nadavara/domain/profile.dart';
import 'package:nadavara/knowledge/foods.dart';

final _p = UserProfile(
    name: 't', sex: Sex.male, birthDate: DateTime(1996, 6, 15),
    heightCm: 170, weightKg: 70, goal: Goal.maintain, dietPref: DietPref.veg);

CoachReply ask(String q) => askCoach(q, _p, now: DateTime(2026, 12, 21), avgDailySteps: 6000);

void main() {
  test('answers calories and protein for a named food', () {
    final r = ask('How much protein is in paneer?');
    expect(r.text, contains('Paneer'));
    expect(r.text, contains('18 g protein'));
    expect(r.sourceIds, ['foods-approx']);
  });

  test('knows everyday Indian names', () {
    expect(ask('calories in chapati').text, contains('Roti'));
    expect(ask('protein in bhindi').text, contains('Okra'));
    expect(ask('calories in mutton').text, contains('Goat'));
    expect(ask('kcal in dahi').text, contains('Curd'));
  });

  test('egg white is not mistaken for egg', () {
    final r = ask('protein in egg white');
    expect(r.text, contains('Egg white'));
    expect(r.text, isNot(contains('Egg, boiled')));
  });

  test('several foods in one question', () {
    final r = ask('calories in rice and dal and curd');
    expect(r.text, contains('Rice'));
    expect(r.text, contains('Toor dal'));
    expect(r.text, contains('Curd'));
  });

  test('questions without a food still go to the old answers', () {
    expect(ask('How many calories should I eat?').text, contains('kcal'));
    expect(ask('How much protein do I need?').text, isNot(contains('per 100 g')));
  });

  test('plain yogurt means curd, not Greek yogurt', () {
    expect(ask('protein in yogurt').text, contains('Curd'));
    expect(ask('protein in greek yogurt').text, contains('Greek yogurt'));
    expect(ask('calories in chaas').text, contains('mixed with water'));
  });

  test('body weight or a baby does not open the wrong article', () {
    for (final q in ['I am 65 kg', 'my baby has fever', 'my son is sick']) {
      expect(ask(q).understood, isFalse, reason: q);
    }
  });

  test('pregnancy, children and older adults get their own answer, never adult targets', () {
    for (final q in ['is walking safe in pregnancy', 'how many calories when pregnant',
        'lose weight while breastfeeding', 'diet plan for pregnant woman']) {
      final r = ask(q);
      expect(r.text, contains('doctor or midwife'), reason: q);
      expect(r.text, isNot(contains('kcal')), reason: q);
    }
    final kid = ask('how much should my kid exercise');
    expect(kid.text, contains('60 minutes'));
    expect(ask('how many calories should my child eat').text, isNot(contains('kcal')));
    expect(ask('exercise for older people').text, contains('balance'));
    expect(ask('I have a desk job').text, contains('sitting'));
  });

  test('guides answer how-to questions, before the general answers', () {
    final want = {
      'how to do squats': 'Mini squat', 'strength exercises at home': 'Wall push-up',
      'how should I warm up before exercise': '6 minutes', 'stretches after a walk': '15 to 20 seconds',
      'how can I sleep better': 'same time every day', 'what is a balanced diet': '250 g',
      'how much fruit and vegetables': '400 g', 'is trans fat bad': '1%',
    };
    want.forEach((q, a) => expect(ask(q).text, contains(a), reason: q));
    // older answers stay as they were
    expect(ask('make me a workout plan').text, contains('Weekly plan'));
    expect(ask('how much sleep do I need').text, contains('7 or more hours'));
    expect(ask('squats give me knee pain').text, contains('get medical help'));
  });

  test('unknown food does not invent numbers', () {
    expect(ask('calories in dragonfruit smoothie').text, isNot(contains('per 100 g')));
  });

  test('every food can be found by its own name', () {
    for (final f in foods) {
      final first = f.name.split(',').first.trim().toLowerCase();
      expect(findFoods(first, take: 5).map((x) => x.name.split(',').first), contains(f.name.split(',').first), reason: f.name);
    }
  });

  test('dry and cooked versions are both shown', () {
    final r = ask('calories in moong dal');
    expect(r.text, contains('Moong dal, cooked'));
    expect(r.text, contains('Moong dal, dry'));
  });

  test('meal-plan protein foods stay on the everyday core list', () {
    for (final d in DietPref.values) {
      final core = foods.take(coreFoodCount).map((f) => f.name).toSet();
      expect(proteinFoods(d).every((f) => core.contains(f.name)), isTrue);
    }
  });

  test('food names are unique and the library is bigger', () {
    final names = foods.map((f) => f.name).toList();
    expect(names.toSet().length, names.length);
    expect(foods.length, greaterThan(60));
  });
}
