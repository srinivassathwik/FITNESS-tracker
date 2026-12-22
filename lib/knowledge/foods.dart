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
];

/// Foods that suit a diet preference, richest in protein first.
List<Food> proteinFoods(DietPref pref, {int take = 6}) {
  final list = foods
      .where((f) => f.diets.contains(pref) && f.protein >= 5)
      .toList()
    ..sort((a, b) => b.protein.compareTo(a.protein));
  return list.take(take).toList();
}
