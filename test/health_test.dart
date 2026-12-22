import 'package:flutter_test/flutter_test.dart';
import 'package:nadavara/domain/health.dart';
import 'package:nadavara/domain/profile.dart';

UserProfile person({
  Sex sex = Sex.male,
  DateTime? birth,
  double h = 170,
  double w = 70,
  Goal goal = Goal.maintain,
  HealthFlags flags = const HealthFlags(),
  double? stride,
}) =>
    UserProfile(
      name: 't',
      sex: sex,
      birthDate: birth ?? DateTime(1996, 6, 15),
      heightCm: h,
      weightKg: w,
      goal: goal,
      dietPref: DietPref.veg,
      flags: flags,
      strideCmOverride: stride,
    );

final now = DateTime(2026, 12, 21);

void main() {
  group('BMI (Asian cut-offs)', () {
    test('70 kg / 170 cm = 24.2 overweight', () {
      final b = bmiOf(70, 170);
      expect(b.value, closeTo(24.22, 0.01));
      expect(b.cls, BmiClass.overweight);
    });
    test('class edges at 18.5, 23, 25', () {
      // choose weights for height 100 cm so BMI == weight
      expect(bmiOf(18.49, 100).cls, BmiClass.underweight);
      expect(bmiOf(18.5, 100).cls, BmiClass.normal);
      expect(bmiOf(22.99, 100).cls, BmiClass.normal);
      expect(bmiOf(23.0, 100).cls, BmiClass.overweight);
      expect(bmiOf(24.99, 100).cls, BmiClass.overweight);
      expect(bmiOf(25.0, 100).cls, BmiClass.obese);
    });
  });

  group('Mifflin-St Jeor', () {
    test('male 30y 70kg 170cm = 1617.5', () {
      expect(bmrMifflin(sex: Sex.male, weightKg: 70, heightCm: 170, age: 30),
          closeTo(1617.5, 0.001));
    });
    test('female 30y 60kg 160cm = 1289', () {
      expect(bmrMifflin(sex: Sex.female, weightKg: 60, heightCm: 160, age: 30),
          closeTo(1289, 0.001));
    });
  });

  group('activity factor from steps', () {
    test('edges', () {
      expect(activityFactorFromSteps(0), 1.2);
      expect(activityFactorFromSteps(4999), 1.2);
      expect(activityFactorFromSteps(5000), 1.375);
      expect(activityFactorFromSteps(7499), 1.375);
      expect(activityFactorFromSteps(7500), 1.55);
      expect(activityFactorFromSteps(9999), 1.55);
      expect(activityFactorFromSteps(10000), 1.725);
    });
  });

  group('age', () {
    test('birthday not yet reached this year', () {
      expect(person(birth: DateTime(2000, 12, 22)).ageOn(now), 25);
    });
    test('birthday today', () {
      expect(person(birth: DateTime(2000, 12, 21)).ageOn(now), 26);
    });
  });

  group('daily plan', () {
    test('maintain: target equals daily energy', () {
      final p = person(); // age 30
      final plan = buildDailyPlan(p, avgDailySteps: 8000, now: now);
      expect(plan.bmr, closeTo(1617.5, 0.001));
      expect(plan.tdee, closeTo(1617.5 * 1.55, 0.01));
      expect(plan.calorieTarget, (1617.5 * 1.55).round());
      expect(plan.waterMl, 2450);
      expect(plan.proteinMinG, (70 * 0.83).round());
      expect(plan.proteinMaxG, 70);
    });
    test('lose: minus 500', () {
      final p = person(goal: Goal.lose);
      final plan = buildDailyPlan(p, avgDailySteps: 8000, now: now);
      expect(plan.calorieTarget, (1617.5 * 1.55 - 500).round());
      expect(plan.proteinMinG, 70);
      expect(plan.proteinMaxG, 84);
      expect(plan.notices, isEmpty);
    });
    test('gain: plus 300', () {
      final p = person(goal: Goal.gain);
      final plan = buildDailyPlan(p, avgDailySteps: 8000, now: now);
      expect(plan.calorieTarget, (1617.5 * 1.55 + 300).round());
    });
    test('floor 1200 for women', () {
      final p = person(sex: Sex.female, h: 150, w: 45, goal: Goal.lose);
      // BMI 20 normal. BMR=450+937.5-150-161=1076.5 *1.2 = 1291.8 -500 < 1200
      final plan = buildDailyPlan(p, avgDailySteps: 2000, now: now);
      expect(plan.calorieTarget, 1200);
    });
    test('floor 1500 for men', () {
      final p = person(h: 160, w: 52, goal: Goal.lose);
      final plan = buildDailyPlan(p, avgDailySteps: 2000, now: now);
      expect(plan.calorieTarget, 1500);
    });
  });

  group('safety rules block targets', () {
    test('under 18', () {
      final p = person(birth: DateTime(2010, 1, 1));
      final plan = buildDailyPlan(p, avgDailySteps: 8000, now: now);
      expect(plan.calorieTarget, isNull);
      expect(plan.targetBlocked, isTrue);
      expect(plan.notices.first.kind, SafetyKind.under18);
    });
    test('exactly 18 is allowed', () {
      final p = person(birth: DateTime(2008, 12, 21));
      final plan = buildDailyPlan(p, avgDailySteps: 8000, now: now);
      expect(plan.calorieTarget, isNotNull);
    });
    test('pregnancy', () {
      final p = person(
          sex: Sex.female,
          flags: const HealthFlags(pregnantOrBreastfeeding: true));
      expect(buildDailyPlan(p, avgDailySteps: 8000, now: now).calorieTarget,
          isNull);
    });
    test('chronic condition', () {
      final p = person(flags: const HealthFlags(chronicCondition: true));
      expect(buildDailyPlan(p, avgDailySteps: 8000, now: now).calorieTarget,
          isNull);
    });
    test('eating disorder history', () {
      final p = person(flags: const HealthFlags(eatingDisorderHistory: true));
      expect(buildDailyPlan(p, avgDailySteps: 8000, now: now).calorieTarget,
          isNull);
    });
    test('underweight + lose weight', () {
      final p = person(h: 170, w: 50, goal: Goal.lose); // BMI 17.3
      final plan = buildDailyPlan(p, avgDailySteps: 8000, now: now);
      expect(plan.calorieTarget, isNull);
      expect(plan.notices.single.kind, SafetyKind.lowBmiWeightLoss);
    });
    test('underweight + gain is allowed', () {
      final p = person(h: 170, w: 50, goal: Goal.gain);
      expect(buildDailyPlan(p, avgDailySteps: 8000, now: now).calorieTarget,
          isNotNull);
    });
    test('fast loss notice is non-blocking', () {
      final n = safetyNotices(person(), now, plannedLossKgPerWeek: 1.5);
      expect(n.single.kind, SafetyKind.fastWeightLoss);
      expect(n.single.blocksTarget, isFalse);
    });
    test('planned -500/day never triggers the fast-loss notice', () {
      final plan = buildDailyPlan(person(goal: Goal.lose),
          avgDailySteps: 8000, now: now);
      expect(plan.notices, isEmpty);
    });
  });

  group('walking helpers', () {
    test('kcal = 3.5 * kg * hours', () {
      expect(walkingKcal(weightKg: 70, minutes: 60), closeTo(245, 0.001));
      expect(walkingKcal(weightKg: 70, minutes: 30), closeTo(122.5, 0.001));
    });
    test('stride defaults', () {
      expect(strideCm(person()), closeTo(70.55, 0.001));
      expect(strideCm(person(sex: Sex.female, h: 160)), closeTo(66.08, 0.001));
      expect(strideCm(person(stride: 80)), 80);
    });
    test('distance', () {
      expect(distanceKm(10000, person(stride: 70)), closeTo(7.0, 0.001));
      expect(distanceKm(0, person()), 0);
    });
  });

  group('input limits', () {
    test('height/weight', () {
      expect(ProfileLimits.checkHeight(null), isNotNull);
      expect(ProfileLimits.checkHeight(99), isNotNull);
      expect(ProfileLimits.checkHeight(100), isNull);
      expect(ProfileLimits.checkHeight(231), isNotNull);
      expect(ProfileLimits.checkWeight(24), isNotNull);
      expect(ProfileLimits.checkWeight(70), isNull);
      expect(ProfileLimits.checkWeight(251), isNotNull);
    });
    test('birth date', () {
      expect(ProfileLimits.checkBirthDate(null, now), isNotNull);
      expect(ProfileLimits.checkBirthDate(DateTime(2027, 1, 1), now), isNotNull);
      expect(ProfileLimits.checkBirthDate(DateTime(2020, 1, 1), now), isNotNull);
      expect(ProfileLimits.checkBirthDate(DateTime(1990, 1, 1), now), isNull);
      expect(ProfileLimits.checkBirthDate(DateTime(1900, 1, 1), now), isNotNull);
    });
  });

  group('profile json round trip', () {
    test('keeps every field', () {
      final p = person(
        goal: Goal.lose,
        stride: 72.5,
        flags: const HealthFlags(chronicCondition: true),
      ).copyWith(targetWeightKg: 65);
      final q = UserProfile.fromJson(p.toJson());
      expect(q.toJson(), p.toJson());
    });
  });
}
