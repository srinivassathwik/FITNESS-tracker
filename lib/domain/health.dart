/// Health formulas and safety rules. Pure Dart, fully unit-tested.
///
/// Every number here comes from a published source (see assets/sources in the
/// guide book). If a rule cannot be applied safely the functions return null or
/// a [SafetyNotice] instead of guessing.
library;

import 'profile.dart';

enum BmiClass { underweight, normal, overweight, obese }

class Bmi {
  const Bmi(this.value, this.cls);
  final double value;
  final BmiClass cls;
}

/// BMI = kg / m^2, classified with the WHO Asia-Pacific cut-offs
/// (overweight from 23, obese from 25), which suit Indian adults.
Bmi bmiOf(double weightKg, double heightCm) {
  final m = heightCm / 100;
  final v = weightKg / (m * m);
  final BmiClass c;
  if (v < 18.5) {
    c = BmiClass.underweight;
  } else if (v < 23) {
    c = BmiClass.normal;
  } else if (v < 25) {
    c = BmiClass.overweight;
  } else {
    c = BmiClass.obese;
  }
  return Bmi(v, c);
}

/// Mifflin-St Jeor resting energy, kcal per day.
double bmrMifflin({
  required Sex sex,
  required double weightKg,
  required double heightCm,
  required int age,
}) {
  final base = 10 * weightKg + 6.25 * heightCm - 5 * age;
  return sex == Sex.male ? base + 5 : base - 161;
}

/// Activity factor taken from the person's measured average daily steps.
double activityFactorFromSteps(num avgDailySteps) {
  if (avgDailySteps < 5000) return 1.2;
  if (avgDailySteps < 7500) return 1.375;
  if (avgDailySteps < 10000) return 1.55;
  return 1.725;
}

/// Why a calorie target was withheld or limited.
enum SafetyKind {
  under18,
  pregnancyOrBreastfeeding,
  chronicCondition,
  eatingDisorderHistory,
  lowBmiWeightLoss,
  fastWeightLoss,
}

class SafetyNotice {
  const SafetyNotice(this.kind, this.message, {required this.blocksTarget});
  final SafetyKind kind;
  final String message;

  /// True when the app must not show a calorie or weight target at all.
  final bool blocksTarget;
}

/// Checks everything that makes a calorie or weight target unsafe to show.
List<SafetyNotice> safetyNotices(UserProfile p, DateTime now,
    {double? plannedLossKgPerWeek}) {
  final out = <SafetyNotice>[];
  final age = p.ageOn(now);
  if (age < 18) {
    out.add(const SafetyNotice(
      SafetyKind.under18,
      'Calorie targets are not given under 18, because growth needs are '
      'different. NadavaRa shows steps and general tips only. Please ask a '
      'doctor or dietitian about food.',
      blocksTarget: true,
    ));
  }
  if (p.flags.pregnantOrBreastfeeding) {
    out.add(const SafetyNotice(
      SafetyKind.pregnancyOrBreastfeeding,
      'During pregnancy or breastfeeding, food and weight advice must come '
      'from your doctor. No calorie target is shown.',
      blocksTarget: true,
    ));
  }
  if (p.flags.chronicCondition) {
    out.add(const SafetyNotice(
      SafetyKind.chronicCondition,
      'With a long-term health condition, diet and exercise limits should be '
      'set by your doctor. No calorie target is shown.',
      blocksTarget: true,
    ));
  }
  if (p.flags.eatingDisorderHistory) {
    out.add(const SafetyNotice(
      SafetyKind.eatingDisorderHistory,
      'Because of your eating history, no calorie or weight targets are shown. '
      'A doctor or counsellor can help you with food safely.',
      blocksTarget: true,
    ));
  }
  final bmi = bmiOf(p.weightKg, p.heightCm);
  if (bmi.cls == BmiClass.underweight && p.goal == Goal.lose) {
    out.add(const SafetyNotice(
      SafetyKind.lowBmiWeightLoss,
      'Your BMI is already below the healthy range, so a weight-loss plan is '
      'not given. Please talk to a doctor.',
      blocksTarget: true,
    ));
  }
  if (plannedLossKgPerWeek != null && plannedLossKgPerWeek > 1.0) {
    out.add(const SafetyNotice(
      SafetyKind.fastWeightLoss,
      'Losing more than 1 kg a week is not recommended. The plan is limited '
      'to a safe pace.',
      blocksTarget: false,
    ));
  }
  return out;
}

class DailyPlan {
  const DailyPlan({
    required this.bmi,
    required this.bmr,
    required this.tdee,
    required this.calorieTarget,
    required this.proteinMinG,
    required this.proteinMaxG,
    required this.waterMl,
    required this.notices,
  });

  final Bmi bmi;
  final double bmr;
  final double tdee;

  /// Null when a safety rule blocks showing a target.
  final int? calorieTarget;
  final int proteinMinG;
  final int proteinMaxG;
  final int waterMl;
  final List<SafetyNotice> notices;

  bool get targetBlocked => calorieTarget == null;
}

/// Builds the daily plan. Calorie target = daily energy -500 (lose) or +300
/// (gain), never below 1200 (women) or 1500 (men).
DailyPlan buildDailyPlan(
  UserProfile p, {
  required num avgDailySteps,
  required DateTime now,
}) {
  final age = p.ageOn(now);
  final bmr = bmrMifflin(
      sex: p.sex, weightKg: p.weightKg, heightCm: p.heightCm, age: age);
  final tdee = bmr * activityFactorFromSteps(avgDailySteps);
  final bmi = bmiOf(p.weightKg, p.heightCm);

  final adjust = switch (p.goal) {
    Goal.lose => -500.0,
    Goal.gain => 300.0,
    Goal.maintain => 0.0,
  };
  // -500 kcal/day is about 0.45 kg a week, always inside the 1 kg limit.
  final lossPerWeek = adjust < 0 ? (-adjust * 7) / 7700 : 0.0;
  final notices = safetyNotices(p, now, plannedLossKgPerWeek: lossPerWeek);
  final blocked = notices.any((n) => n.blocksTarget);

  final floor = p.sex == Sex.female ? 1200.0 : 1500.0;
  int? target;
  if (!blocked) {
    final raw = tdee + adjust;
    target = (raw < floor ? floor : raw).round();
  }

  // 0.83 g/kg is the ICMR-NIN allowance; 1.0-1.2 g/kg when losing or gaining.
  final lo = p.goal == Goal.maintain ? 0.83 : 1.0;
  final hi = p.goal == Goal.maintain ? 1.0 : 1.2;

  return DailyPlan(
    bmi: bmi,
    bmr: bmr,
    tdee: tdee,
    calorieTarget: target,
    proteinMinG: (p.weightKg * lo).round(),
    proteinMaxG: (p.weightKg * hi).round(),
    waterMl: (p.weightKg * 35).round(),
    notices: notices,
  );
}

/// Walking calories using MET 3.5 (moderate walking): kcal = MET x kg x hours.
double walkingKcal({required double weightKg, required double minutes}) =>
    3.5 * weightKg * (minutes / 60.0);

/// Steps -> distance using stride length. Default stride is height x 0.415
/// (men) or 0.413 (women), unless calibration set a personal value.
double strideCm(UserProfile p) {
  final override = p.strideCmOverride;
  if (override != null) return override;
  return p.heightCm * (p.sex == Sex.male ? 0.415 : 0.413);
}

double distanceKm(int steps, UserProfile p) => steps * strideCm(p) / 100000.0;
