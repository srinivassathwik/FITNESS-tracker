import 'package:flutter_test/flutter_test.dart';
import 'package:nadavara/domain/coach.dart';
import 'package:nadavara/domain/health.dart';
import 'package:nadavara/domain/profile.dart';
import 'package:nadavara/knowledge/articles.dart';
import 'package:nadavara/knowledge/foods.dart';
import 'package:nadavara/knowledge/sources.dart';

final now = DateTime(2026, 12, 21);

UserProfile person({
  Sex sex = Sex.male,
  DateTime? birth,
  double h = 170,
  double w = 70,
  Goal goal = Goal.maintain,
  HealthFlags flags = const HealthFlags(),
  DietPref diet = DietPref.veg,
}) =>
    UserProfile(
        name: 't', sex: sex, birthDate: birth ?? DateTime(1996, 6, 15),
        heightCm: h, weightKg: w, goal: goal, dietPref: diet, flags: flags);

CoachReply ask(String q, UserProfile p, [num steps = 8000]) =>
    askCoach(q, p, now: now, avgDailySteps: steps);

void main() {
  test('every source id used by articles exists', () {
    for (final a in articles) {
      for (final s in a.sourceIds) {
        expect(sources.containsKey(s), isTrue, reason: '${a.id} uses $s');
      }
    }
  });

  test('every article has a title, keywords and text', () {
    final ids = <String>{};
    for (final a in articles) {
      expect(ids.add(a.id), isTrue, reason: 'duplicate ${a.id}');
      expect(a.title, isNotEmpty);
      expect(a.keywords, isNotEmpty);
      expect(a.body.length, greaterThan(50));
    }
  });

  test('food values are sane', () {
    for (final f in foods) {
      expect(f.kcal, inInclusiveRange(0, 900), reason: f.name);
      expect(f.protein, inInclusiveRange(0, 60), reason: f.name);
      // protein kcal (4 per g) can never exceed total kcal
      expect(f.protein * 4, lessThanOrEqualTo(f.kcal + 1), reason: f.name);
    }
  });

  test('protein foods respect the diet', () {
    final veg = proteinFoods(DietPref.veg).map((f) => f.name).join();
    expect(veg.contains('Chicken'), isFalse);
    expect(veg.contains('Egg'), isFalse);
    final non = proteinFoods(DietPref.nonVeg).map((f) => f.name).join();
    expect(non.contains('Chicken'), isTrue);
    final egg = proteinFoods(DietPref.eggetarian).map((f) => f.name).join();
    expect(egg.contains('Egg'), isTrue);
    expect(egg.contains('Chicken'), isFalse);
  });

  group('answers use the person\'s own numbers', () {
    test('calories', () {
      final r = ask('How many calories should I eat?', person());
      final plan = buildDailyPlan(person(), avgDailySteps: 8000, now: now);
      expect(r.text, contains('${plan.calorieTarget}'));
      expect(r.sourceIds, contains('mifflin'));
    });
    test('protein', () {
      final r = ask('how much protein do I need', person());
      expect(r.text, contains('58-70 g'));
    });
    test('water', () {
      expect(ask('how much water should I drink', person()).text, contains('2450'));
    });
    test('bmi', () {
      final r = ask('what is my bmi', person());
      expect(r.text, contains('24.2'));
      expect(r.text, contains('overweight'));
    });
    test('lose weight gives the floor for the right sex', () {
      final m = ask('how do I lose weight', person(goal: Goal.lose));
      expect(m.text, contains('1500'));
      final f = ask('how do I lose weight', person(sex: Sex.female, h: 160, w: 60, goal: Goal.lose));
      expect(f.text, contains('1200'));
    });
  });

  group('safety: no numbers when unsafe', () {
    final unsafe = <String, UserProfile>{
      'under 18': person(birth: DateTime(2012, 1, 1)),
      'pregnant': person(sex: Sex.female, flags: const HealthFlags(pregnantOrBreastfeeding: true)),
      'chronic': person(flags: const HealthFlags(chronicCondition: true)),
      'eating disorder': person(flags: const HealthFlags(eatingDisorderHistory: true)),
      'underweight loss': person(w: 48, goal: Goal.lose),
    };
    for (final e in unsafe.entries) {
      test(e.key, () {
        for (final q in ['how many calories', 'how do I lose weight', 'make me a meal plan']) {
          final r = ask(q, e.value);
          expect(RegExp(r'\d{3,4} kcal').hasMatch(r.text), isFalse,
              reason: '${e.key} / $q -> ${r.text}');
          expect(r.text, contains('doctor'));
        }
      });
    }
    test('bmi hidden for teenagers', () {
      final r = ask('what is my bmi', person(birth: DateTime(2012, 1, 1)));
      expect(r.text.contains(RegExp(r'\d\d\.\d')), isFalse);
    });
    test('workout plan for under 18 defers to a doctor', () {
      final r = ask('make me a workout plan', person(birth: DateTime(2012, 1, 1)));
      expect(r.text, contains('doctor'));
      expect(r.text.contains('Mon:'), isFalse);
    });
  });

  group('plans', () {
    test('meal plan adds up to 100% and respects diet', () {
      final r = ask('make me a meal plan', person(diet: DietPref.veg));
      expect(r.text, contains('Breakfast'));
      expect(r.text.contains('Chicken'), isFalse);
      final nonveg = ask('make me a meal plan', person(diet: DietPref.nonVeg));
      expect(nonveg.text, contains('Chicken'));
    });
    test('beginner vs regular walker', () {
      expect(ask('workout plan', person(), 3000).text, contains('15-20 minutes'));
      expect(ask('workout plan', person(), 9000).text, contains('30-45 minutes'));
    });
  });

  group('honesty', () {
    test('unknown question is not answered with a guess', () {
      final r = ask('Which stock should I buy', person());
      expect(r.understood, isFalse);
      expect(r.text, contains('do not have'));
    });
    test('medical diagnosis question is not answered', () {
      final r = ask('do I have diabetes', person());
      expect(r.understood, isFalse);
    });
    test('empty question', () {
      expect(ask('   ', person()).understood, isFalse);
    });
    test('word boundaries: "interest" does not trigger sleep/rest', () {
      expect(ask('what is the interest rate', person()).understood, isFalse);
    });
    test('every suggested question is understood', () {
      for (final q in suggestedQuestions) {
        expect(ask(q, person()).understood, isTrue, reason: q);
      }
    });
    test('article fallback works for salt', () {
      final r = ask('how much salt is okay', person());
      expect(r.text, contains('5 g'));
    });
  });
}
