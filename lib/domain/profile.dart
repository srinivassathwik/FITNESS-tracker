/// Plain data classes for the user's body profile. No Flutter imports so the
/// logic can be unit-tested fast.
library;

enum Sex { male, female }

enum Goal { lose, maintain, gain }

enum DietPref { veg, eggetarian, nonVeg }

/// Health situations where an app must not give calorie or weight targets.
class HealthFlags {
  const HealthFlags({
    this.pregnantOrBreastfeeding = false,
    this.chronicCondition = false,
    this.eatingDisorderHistory = false,
  });

  final bool pregnantOrBreastfeeding;
  final bool chronicCondition;
  final bool eatingDisorderHistory;

  bool get any =>
      pregnantOrBreastfeeding || chronicCondition || eatingDisorderHistory;

  Map<String, Object?> toJson() => {
        'pregnant': pregnantOrBreastfeeding,
        'chronic': chronicCondition,
        'ed': eatingDisorderHistory,
      };

  factory HealthFlags.fromJson(Map<String, Object?> j) => HealthFlags(
        pregnantOrBreastfeeding: j['pregnant'] == true,
        chronicCondition: j['chronic'] == true,
        eatingDisorderHistory: j['ed'] == true,
      );
}

class UserProfile {
  const UserProfile({
    required this.name,
    required this.sex,
    required this.birthDate,
    required this.heightCm,
    required this.weightKg,
    required this.goal,
    required this.dietPref,
    this.targetWeightKg,
    this.flags = const HealthFlags(),
    this.strideCmOverride,
  });

  final String name;
  final Sex sex;
  final DateTime birthDate;
  final double heightCm;
  final double weightKg;
  final Goal goal;
  final DietPref dietPref;
  final double? targetWeightKg;
  final HealthFlags flags;

  /// Stride length set by the calibration walk. Null means "use the formula".
  final double? strideCmOverride;

  /// Whole years of age on [now].
  int ageOn(DateTime now) {
    var age = now.year - birthDate.year;
    final hadBirthday = now.month > birthDate.month ||
        (now.month == birthDate.month && now.day >= birthDate.day);
    if (!hadBirthday) age -= 1;
    return age;
  }

  UserProfile copyWith({
    String? name,
    Sex? sex,
    DateTime? birthDate,
    double? heightCm,
    double? weightKg,
    Goal? goal,
    DietPref? dietPref,
    double? targetWeightKg,
    bool clearTargetWeight = false,
    HealthFlags? flags,
    double? strideCmOverride,
    bool clearStride = false,
  }) {
    return UserProfile(
      name: name ?? this.name,
      sex: sex ?? this.sex,
      birthDate: birthDate ?? this.birthDate,
      heightCm: heightCm ?? this.heightCm,
      weightKg: weightKg ?? this.weightKg,
      goal: goal ?? this.goal,
      dietPref: dietPref ?? this.dietPref,
      targetWeightKg:
          clearTargetWeight ? null : (targetWeightKg ?? this.targetWeightKg),
      flags: flags ?? this.flags,
      strideCmOverride:
          clearStride ? null : (strideCmOverride ?? this.strideCmOverride),
    );
  }

  Map<String, Object?> toJson() => {
        'name': name,
        'sex': sex.name,
        'birth': birthDate.toIso8601String(),
        'height': heightCm,
        'weight': weightKg,
        'goal': goal.name,
        'diet': dietPref.name,
        'target': targetWeightKg,
        'flags': flags.toJson(),
        'stride': strideCmOverride,
      };

  factory UserProfile.fromJson(Map<String, Object?> j) {
    T pick<T extends Enum>(List<T> values, Object? raw, T fallback) {
      for (final v in values) {
        if (v.name == raw) return v;
      }
      return fallback;
    }

    return UserProfile(
      name: (j['name'] as String?) ?? '',
      sex: pick(Sex.values, j['sex'], Sex.male),
      birthDate: DateTime.parse(j['birth'] as String),
      heightCm: (j['height'] as num).toDouble(),
      weightKg: (j['weight'] as num).toDouble(),
      goal: pick(Goal.values, j['goal'], Goal.maintain),
      dietPref: pick(DietPref.values, j['diet'], DietPref.veg),
      targetWeightKg: (j['target'] as num?)?.toDouble(),
      flags: HealthFlags.fromJson(
          (j['flags'] as Map?)?.cast<String, Object?>() ?? const {}),
      strideCmOverride: (j['stride'] as num?)?.toDouble(),
    );
  }
}

/// Limits used to reject impossible inputs. Entering anything outside these
/// ranges shows a message instead of producing a nonsense plan.
class ProfileLimits {
  static const double minHeightCm = 100;
  static const double maxHeightCm = 230;
  static const double minWeightKg = 25;
  static const double maxWeightKg = 250;
  static const int minAge = 10;
  static const int maxAge = 100;

  /// Returns an error message, or null when the value is acceptable.
  static String? checkHeight(double? v) {
    if (v == null) return 'Enter your height in cm.';
    if (v < minHeightCm || v > maxHeightCm) {
      return 'Height should be between ${minHeightCm.round()} and ${maxHeightCm.round()} cm.';
    }
    return null;
  }

  static String? checkWeight(double? v) {
    if (v == null) return 'Enter your weight in kg.';
    if (v < minWeightKg || v > maxWeightKg) {
      return 'Weight should be between ${minWeightKg.round()} and ${maxWeightKg.round()} kg.';
    }
    return null;
  }

  static String? checkBirthDate(DateTime? d, DateTime now) {
    if (d == null) return 'Choose your date of birth.';
    if (d.isAfter(now)) return 'Date of birth cannot be in the future.';
    var age = now.year - d.year;
    if (now.month < d.month || (now.month == d.month && now.day < d.day)) {
      age -= 1;
    }
    if (age < minAge) return 'NadavaRa is for ages $minAge and above.';
    if (age > maxAge) return 'Please check the date of birth.';
    return null;
  }
}
