/// Approximate typical energy and protein per 100 g. Values are rounded and
/// meant for planning, not for medical diets.
library;

import '../domain/profile.dart';

class Food {
  const Food(this.name, this.kcal, this.protein, this.diets, {this.note = ''});
  final String name;
  final int kcal; // per 100 g
  final double protein; // grams per 100 g
  final Set<DietPref> diets; // who can eat it
  final String note;
}

const _veg = {DietPref.veg, DietPref.eggetarian, DietPref.nonVeg};
const _egg = {DietPref.eggetarian, DietPref.nonVeg};
const _non = {DietPref.nonVeg};

/// How many foods at the top of [foods] are the everyday staples used in meal plans.
const coreFoodCount = 19;

const foods = <Food>[
  Food('Rice, cooked', 130, 2.7, _veg),
  Food('Oats, dry', 389, 16.9, _veg),
  Food('Potato, boiled', 87, 1.9, _veg),
  Food('Toor dal, cooked', 100, 6.0, _veg, note: 'thin home-style dal; thick dal has more'),
  Food('Chickpeas (chana), boiled', 164, 8.9, _veg),
  Food('Rajma, boiled', 127, 8.7, _veg),
  Food('Soya chunks, dry', 345, 52.0, _veg),
  Food('Paneer', 265, 18.0, _veg),
  Food('Curd, whole milk', 61, 3.5, _veg),
  Food('Milk, whole', 61, 3.2, _veg),
  Food('Peanuts, raw', 567, 25.8, _veg),
  Food('Almonds', 579, 21.2, _veg),
  Food('Spinach, raw', 23, 2.9, _veg),
  Food('Banana', 89, 1.1, _veg),
  Food('Apple', 52, 0.3, _veg),
  Food('Egg, boiled', 155, 13.0, _egg),
  Food('Chicken breast, cooked', 165, 31.0, _non),
  Food('Cooking oil', 884, 0.0, _veg),
  Food('Sugar', 387, 0.0, _veg),
  // ---- more foods: approximate typical values per 100 g (USDA / IFCT style) ----
  Food('Roti / chapati', 297, 11.3, _veg, note: 'packaged plain roti; one home roti is about 35-40 g'),
  Food('Brown rice, cooked', 123, 2.7, _veg),
  Food('Quinoa, cooked', 120, 4.4, _veg),
  Food('Poha (flattened rice), dry', 346, 6.6, _veg),
  Food('Wheat flour (atta), whole', 340, 12.0, _veg),
  Food('Besan (gram flour)', 387, 22.4, _veg),
  Food('Bread, whole wheat', 252, 12.5, _veg),
  Food('Sweet potato, boiled', 76, 1.4, _veg),
  Food('Moong dal, cooked', 105, 7.0, _veg),
  Food('Moong dal, dry', 347, 24.0, _veg),
  Food('Masoor dal, cooked', 116, 9.0, _veg),
  Food('Green peas, boiled', 84, 5.4, _veg),
  Food('Tofu, firm', 145, 17.0, _veg),
  Food('Greek yogurt, plain, fat-free', 59, 10.0, _veg),
  Food('Buttermilk, cultured low-fat', 40, 3.3, _veg, note: 'home-made chaas is mixed with water, so it has less'),
  Food('Cheese, cheddar', 403, 24.9, _veg),
  Food('Carrot', 41, 0.9, _veg),
  Food('Tomato', 18, 0.9, _veg),
  Food('Cucumber', 15, 0.7, _veg),
  Food('Cauliflower', 25, 1.9, _veg),
  Food('Cabbage', 25, 1.3, _veg),
  Food('Okra (bhindi)', 33, 1.9, _veg),
  Food('Brinjal (eggplant)', 25, 1.0, _veg),
  Food('Mango', 60, 0.8, _veg),
  Food('Orange', 47, 0.9, _veg),
  Food('Papaya', 43, 0.5, _veg),
  Food('Guava', 68, 2.6, _veg),
  Food('Watermelon', 30, 0.6, _veg),
  Food('Grapes', 69, 0.7, _veg),
  Food('Pomegranate', 83, 1.7, _veg),
  Food('Walnuts', 654, 15.2, _veg),
  Food('Cashews', 553, 18.2, _veg),
  Food('Chia seeds', 486, 16.5, _veg),
  Food('Flax seeds', 534, 18.3, _veg),
  Food('Sunflower seeds', 584, 20.8, _veg),
  Food('Ghee', 876, 0.3, _veg),
  Food('Butter', 717, 0.9, _veg),
  Food('Jaggery', 383, 0.4, _veg),
  Food('Honey', 304, 0.3, _veg),
  Food('Egg white', 52, 10.9, _egg),
  Food('Chicken thigh, cooked', 209, 26.0, _non),
  Food('Fish, salmon, cooked', 206, 22.1, _non),
  Food('Tuna, canned in water', 116, 25.5, _non),
  Food('Prawns (shrimp), cooked', 99, 24.0, _non),
  Food('Goat meat (mutton), cooked', 143, 27.0, _non),
];

/// Words people use for a food that differ from its list name.
const _foodAliases = <String, String>{
  'chapati': 'roti / chapati',
  'chapatti': 'roti / chapati',
  'roti': 'roti / chapati',
  'atta': 'wheat flour (atta), whole',
  'flour': 'wheat flour (atta), whole',
  'besan': 'besan (gram flour)',
  'poha': 'poha (flattened rice), dry',
  'bhindi': 'okra (bhindi)',
  'okra': 'okra (bhindi)',
  'brinjal': 'brinjal (eggplant)',
  'eggplant': 'brinjal (eggplant)',
  'baingan': 'brinjal (eggplant)',
  'mutton': 'goat meat (mutton), cooked',
  'goat': 'goat meat (mutton), cooked',
  'prawn': 'prawns (shrimp), cooked',
  'prawns': 'prawns (shrimp), cooked',
  'shrimp': 'prawns (shrimp), cooked',
  'salmon': 'fish, salmon, cooked',
  'tuna': 'tuna, canned in water',
  'tofu': 'tofu, firm',
  'yogurt': 'curd, whole milk',
  'greek yogurt': 'greek yogurt, plain, fat-free',
  'chaas': 'buttermilk, cultured low-fat',
  'dahi': 'curd, whole milk',
  'curd': 'curd, whole milk',
  'chana': 'chickpeas (chana), boiled',
  'chickpeas': 'chickpeas (chana), boiled',
  'toor dal': 'toor dal, cooked',
  'moong dal': 'moong dal, cooked',
  'masoor dal': 'masoor dal, cooked',
  'dal': 'toor dal, cooked',
  'soya': 'soya chunks, dry',
  'soy chunks': 'soya chunks, dry',
  'peas': 'green peas, boiled',
  'egg white': 'egg white',
  'egg': 'egg, boiled',
  'eggs': 'egg, boiled',
  'chicken': 'chicken breast, cooked',
  'chicken thigh': 'chicken thigh, cooked',
  'rice': 'rice, cooked',
  'brown rice': 'brown rice, cooked',
  'oats': 'oats, dry',
  'potato': 'potato, boiled',
  'sweet potato': 'sweet potato, boiled',
  'peanuts': 'peanuts, raw',
  'peanut': 'peanuts, raw',
  'milk': 'milk, whole',
  'oil': 'cooking oil',
  'bread': 'bread, whole wheat',
  'cheese': 'cheese, cheddar',
  'walnut': 'walnuts',
  'almond': 'almonds',
  'cashew': 'cashews',
  'banana': 'banana',
  'apple': 'apple',
  'sugar': 'sugar',
  'paneer': 'paneer',
  'spinach': 'spinach, raw',
};

/// Foods named in a question (at most [take]), longest names first so that
/// "egg white" is not read as "egg". Matching is by whole words.
List<Food> findFoods(String question, {int take = 3}) {
  final q = question.toLowerCase();
  final keys = <String, String>{
    for (final f in foods) f.name.toLowerCase().split(',').first.trim(): f.name.toLowerCase(),
    ..._foodAliases,
  };
  final order = keys.keys.toList()..sort((a, b) => b.length.compareTo(a.length));
  final out = <Food>[];
  var left = q;
  for (final k in order) {
    final re = RegExp('\\b${RegExp.escape(k)}\\b');
    if (!re.hasMatch(left)) continue;
    final target = keys[k]!;
    final hit = foods.where((f) => f.name.toLowerCase() == target).toList();
    if (hit.isEmpty || out.contains(hit.first)) continue;
    // "moong dal" has a dry and a cooked entry: show both, they differ a lot.
    final base = hit.first.name.toLowerCase().split(',').first.trim();
    final isBaseName = k == base;
    for (final f in foods) {
      final same = f.name.toLowerCase().split(',').first.trim() == base;
      if ((f == hit.first || (isBaseName && same)) && !out.contains(f)) out.add(f);
    }
    left = left.replaceAll(re, ' '); // a matched word cannot match again
    if (out.length >= take + 1) break;
  }
  return out;
}

/// Foods that suit a diet preference, richest in protein first.
List<Food> proteinFoods(DietPref pref, {int take = 6}) {
  // Only the everyday core foods (the first [coreFoodCount]) are suggested in meal plans.
  // The rest of the library is for "calories in ..." questions, where dense foods such
  // as seeds and flours would crowd out the staples.
  final list = foods
      .take(coreFoodCount)
      .where((f) => f.diets.contains(pref) && f.protein >= 5)
      .toList()
    ..sort((a, b) => b.protein.compareTo(a.protein));
  return list.take(take).toList();
}
