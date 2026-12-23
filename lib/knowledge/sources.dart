/// Where each fact in the offline library comes from.
library;

class Source {
  const Source(this.id, this.title);
  final String id;
  final String title;
}

const sources = <String, Source>{
  'who-pa': Source('who-pa',
      'WHO Guidelines on Physical Activity and Sedentary Behaviour, 2020'),
  'icmr-dgi': Source(
      'icmr-dgi', 'ICMR-NIN, Dietary Guidelines for Indians, 2024'),
  'icmr-rda': Source('icmr-rda',
      'ICMR-NIN, Nutrient Requirements for Indians (RDA/EAR), 2020'),
  'who-bmi': Source('who-bmi',
      'WHO Expert Consultation, Lancet 2004;363:157-163 (BMI cut-offs for Asian populations)'),
  'mifflin': Source('mifflin',
      'Mifflin MD et al., Am J Clin Nutr 1990;51:241-247 (resting energy equation)'),
  'compendium': Source('compendium',
      'Compendium of Physical Activities (Ainsworth et al.), MET values'),
  'steps-2025': Source('steps-2025',
      'Ding D et al., Lancet Public Health 2025;10(8):e668-e681 (daily steps and health outcomes)'),
  'steps-2022': Source('steps-2022',
      'Paluch AE et al., Lancet Public Health 2022;7(3):e219-e228 (daily steps and mortality)'),
  'sleep-aasm': Source('sleep-aasm',
      'Watson NF et al., Sleep 2015;38(6):843-844 (AASM and SRS consensus: 7 or more hours for adults)'),
  'who-sugar': Source('who-sugar',
      'WHO guideline: sugars intake for adults and children, 2015'),
  'nhs-strength': Source('nhs-strength', 'NHS (UK), Strength exercises'),
  'nhs-warmup': Source('nhs-warmup', 'NHS (UK), How to warm up before exercising'),
  'nhs-stretch': Source('nhs-stretch', 'NHS (UK), How to stretch after exercising'),
  'who-diet': Source('who-diet', 'WHO, Healthy diet fact sheet'),
  'icmr-plate': Source('icmr-plate', 'ICMR-NIN, My Plate for the Day (about 2,000 kcal)'),
  'cdc-sleep': Source('cdc-sleep', 'CDC (USA), Tips for Good Sleep'),
  'foods-approx': Source('foods-approx',
      'Approximate typical values per 100 g (USDA-style reference values). Real foods vary; the packet label or IFCT 2017 tables are more exact.'),
};
