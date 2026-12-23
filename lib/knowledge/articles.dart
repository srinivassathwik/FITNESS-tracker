/// Short offline articles. Every claim lists its source id (see sources.dart).
library;

class Article {
  const Article(this.id, this.title, this.keywords, this.body, this.sourceIds);
  final String id;
  final String title;
  final List<String> keywords;
  final String body;
  final List<String> sourceIds;
}

const articles = <Article>[
  Article(
    'steps-target',
    'How many steps do you need?',
    ['steps', 'step', 'goal', '10000', '10,000', '7000', 'target', 'walk', 'walking'],
    'A 2025 review of 57 studies found that health benefits grow quickly as '
        'people move from about 2,000 to 5,000-7,000 steps a day, and that '
        'beyond about 7,000 steps the extra benefit for most outcomes was '
        'modest. 10,000 steps was linked with somewhat lower risk for some '
        'outcomes, so it is a fine goal if it suits you, but it is not a magic '
        'number. A 2022 analysis found the risk of early death kept falling '
        'until about 6,000-8,000 steps a day for people aged 60 and over, and '
        'until about 8,000-10,000 for younger adults. Start from your own '
        'average and add a little each week.',
    ['steps-2025', 'steps-2022'],
  ),
  Article(
    'activity-minutes',
    'How much exercise per week?',
    ['exercise', 'minutes', 'week', 'activity', 'moderate', 'vigorous', 'strength', 'muscle', 'workout'],
    'WHO advises adults to do 150-300 minutes of moderate activity (such as '
        'brisk walking) a week, or 75-150 minutes of vigorous activity, or an '
        'equivalent mix. Muscle-strengthening activity on 2 or more days a '
        'week adds further benefit. ICMR-NIN suggests 30-45 minutes of '
        'physical activity on most days for adults. Some activity is better '
        'than none: start small and build up.',
    ['who-pa', 'icmr-dgi'],
  ),
  Article(
    'sleep',
    'Sleep',
    ['sleep', 'rest', 'tired', 'insomnia', 'bed', 'recovery'],
    'Adults should regularly sleep 7 or more hours a night for good health, '
        'according to a consensus statement of the American Academy of Sleep '
        'Medicine and the Sleep Research Society. Going to bed and waking at '
        'similar times each day helps. If you often sleep far less than this '
        'and feel unwell, please speak to a doctor.',
    ['sleep-aasm'],
  ),
  Article(
    'bmi',
    'What BMI means',
    ['bmi', 'body mass', 'overweight', 'obese', 'underweight', 'healthy weight'],
    'BMI is weight in kg divided by height in metres squared. For Asian '
        'adults the WHO expert consultation suggests: under 18.5 underweight, '
        '18.5 to 22.9 healthy range, 23 to 24.9 overweight, 25 and above '
        'obese. These lower cut-offs are used because health risks rise at a '
        'lower BMI in Asian populations. BMI is a screening number only: it '
        'cannot tell muscle from fat, and it does not apply to children, '
        'pregnant women or very muscular people.',
    ['who-bmi'],
  ),
  Article(
    'calories',
    'How your daily calories are estimated',
    ['calorie', 'calories', 'kcal', 'energy', 'bmr', 'tdee', 'metabolism'],
    'Resting energy (BMR) is estimated with the Mifflin-St Jeor equation: '
        '10 x weight(kg) + 6.25 x height(cm) - 5 x age, then +5 for men or '
        '-161 for women. It is multiplied by an activity factor from your '
        'measured steps: 1.2 under 5,000 steps a day, 1.375 for 5,000-7,499, '
        '1.55 for 7,500-9,999 and 1.725 from 10,000. This is an estimate: '
        'real needs differ by about 10% between people. Watch your weight '
        'over 3-4 weeks and adjust.',
    ['mifflin'],
  ),
  Article(
    'protein',
    'Protein',
    ['protein', 'muscle', 'dal', 'paneer', 'egg', 'supplement', 'powder', 'whey'],
    'The ICMR-NIN recommended allowance for healthy adults is about 0.83 g '
        'of protein per kg of body weight a day. People who are losing weight '
        'or doing regular strength training often aim for 1.0-1.2 g per kg. '
        'ICMR-NIN advises getting protein from food (dal, pulses, milk, curd, '
        'paneer, eggs, fish, chicken, nuts) and cautions against protein '
        'powders for building muscle. People with kidney disease must follow '
        'their doctor\'s advice on protein.',
    ['icmr-rda', 'icmr-dgi'],
  ),
  Article(
    'salt-sugar',
    'Salt, sugar and processed food',
    ['salt', 'sugar', 'sweet', 'processed', 'junk', 'packaged', 'cold drink', 'oil', 'fat'],
    'ICMR-NIN advises limiting added salt to a maximum of 5 g a day and '
        'choosing iodised salt. It advises limiting high-fat, high-sugar and '
        'high-salt foods and ultra-processed foods, and avoiding drinks with '
        'added sugar such as cold drinks and packaged fruit juices. WHO '
        'advises that free sugars should be less than 10% of daily energy.',
    ['icmr-dgi', 'who-sugar'],
  ),
  Article(
    'weight-loss',
    'Losing weight safely',
    ['lose weight', 'weight loss', 'fat', 'slim', 'diet', 'reduce weight', 'belly'],
    'A steady loss of about 0.25-0.5 kg a week is a gentle pace. Eating about '
        '500 kcal a day less than you use gives a loss of roughly 0.45 kg a '
        'week. NadavaRa never plans faster than 1 kg a week and never goes '
        'below 1,200 kcal a day for women or 1,500 kcal for men. Weight loss '
        'plans are not given to people under 18, who are pregnant or '
        'breastfeeding, who have a long-term condition, who have a history of '
        'eating disorders, or whose BMI is already below 18.5.',
    ['mifflin', 'who-bmi'],
  ),
  Article(
    'weight-gain',
    'Gaining weight healthily',
    ['gain weight', 'weight gain', 'bulk', 'underweight', 'thin'],
    'Eating about 300 kcal a day more than you use is a gentle way to gain. '
        'Add energy-dense whole foods (nuts, milk, curd, paneer, eggs, banana) '
        'and do strength exercise so that the gain includes muscle. If you are '
        'underweight without trying to be, a doctor should check for a cause.',
    ['mifflin', 'icmr-dgi'],
  ),
  Article(
    'walking-cals',
    'Calories burned walking',
    ['burn', 'walking calories', 'calories burned', 'met'],
    'Moderate walking is about 3.5 METs in the Compendium of Physical '
        'Activities. Calories burned = 3.5 x your weight in kg x hours walked. '
        'For a 70 kg person, one hour of walking burns about 245 kcal. Faster '
        'walking, hills and carrying loads burn more.',
    ['compendium'],
  ),
  Article(
    'water',
    'Water',
    ['water', 'hydration', 'drink', 'thirst', 'fluid'],
    'There is no single official daily amount. A common rule of thumb is '
        'about 35 ml per kg of body weight, from all drinks and foods, and '
        'more in hot weather or when exercising. Pale yellow urine and not '
        'feeling thirsty are good signs. People with heart or kidney disease '
        'should follow their doctor\'s limits.',
    [],
  ),
  Article(
    'sitting',
    'Sitting less',
    ['sitting', 'sedentary', 'desk job', 'office'],
    'WHO advises everyone to limit the time spent sitting or lying down. '
        'Replacing sedentary time with physical activity of any intensity, '
        'even light movement, brings benefit. WHO sets no exact limit. '
        'A simple habit to try: stand up and walk for a few minutes every hour.',
    ['who-pa'],
  ),
  Article(
    'older-adults',
    'Activity for adults aged 65 and over',
    ['older people', 'older adult', 'older adults', 'old age', 'elderly', 'seniors', 'senior citizen', 'falls', 'grandparent', 'over 65'],
    'WHO advises the same weekly amount for older adults as for other adults: '
        '150-300 minutes of moderate activity. On 3 or more days a week it '
        'adds activities that train balance and strength, which help prevent '
        'falls. People with health conditions should do what their ability and '
        'condition allow and ask their doctor first.',
    ['who-pa'],
  ),
  Article(
    'children-activity',
    'Activity for children and teenagers',
    ['child', 'children', 'kid', 'kids', 'teen', 'teenager'],
    'WHO advises children and adolescents aged 5-17 to average 60 minutes a '
        'day of moderate-to-vigorous activity across the week. On at least '
        '3 days a week this should include vigorous activity and activities '
        'that strengthen muscle and bone. Limit screen time spent sitting.',
    ['who-pa'],
  ),
  Article(
    'pregnancy-activity',
    'Activity during and after pregnancy',
    ['pregnant', 'pregnancy', 'postpartum', 'breast feeding', 'after delivery', 'breastfeeding'],
    'WHO advises pregnant and postpartum women without a medical reason '
        'to avoid it to do at least 150 minutes of moderate activity a week. '
        'Every pregnancy is different, so ask your doctor or midwife what is '
        'right for you before you start or change your routine.',
    ['who-pa'],
  ),
  Article(
    'strength-home',
    'Strength exercises at home, step by step',
    ['strength exercise', 'strength exercises', 'strength training', 'home workout', 'exercises at home', 'exercise at home',
      'sit to stand', 'squat', 'squats', 'push up', 'push ups', 'pushup', 'pushups', 'push-up', 'push-ups', 'press up',
      'calf raise', 'calf raises', 'biceps', 'bicep', 'without gym', 'no gym', 'no equipment'],
    'Do these at least twice a week. Use a firm chair without wheels, go slowly and add repetitions over time.\n\n'
        'Sit-to-stand: sit at the edge of the chair, feet hip-width apart. Stand up using your legs, then sit down slowly. 5 times.\n\n'
        'Mini squat: hold the chair back. Bend your knees as far as is comfortable, back straight, knees facing forward, then rise. 5 times.\n\n'
        'Calf raise: hold the chair back. Lift both heels slowly, then lower them. 5 times.\n\n'
        'Wall push-up: stand an arm\'s length from a wall, palms flat at chest height. Bend your arms with elbows close to your sides, then push back. '
        '3 sets of 5 to 10.\n\n'
        'Arm curl: hold two filled water bottles, arms at your sides. Curl up to the shoulder and lower slowly. 3 sets of 5 for each arm.\n\n'
        'Stop if you feel pain or unwell. If you have a health condition or are pregnant, ask your doctor first.',
    ['nhs-strength'],
  ),
  Article(
    'warm-up',
    'Warming up and cooling down',
    ['warm up', 'warmup', 'warm-up', 'warming up', 'cool down', 'cooldown', 'before exercise', 'after exercise', 'before workout', 'after workout'],
    'Before exercise, warm up for at least 6 minutes. Start by marching on the spot for about 3 minutes, swinging your arms, '
        'then add small knee bends (no lower than about 10 cm). Before a walk or run, simply start slowly.\n\n'
        'Afterwards, slow down gradually and take about 5 minutes for gentle stretches.',
    ['nhs-warmup', 'nhs-stretch'],
  ),
  Article(
    'stretching',
    'Simple stretches after exercise',
    ['stretch', 'stretches', 'stretching', 'flexibility', 'hamstring', 'stiff'],
    'Hold each stretch for 15 to 20 seconds, without bouncing.\n\n'
        'Buttocks: lie on your back, knees up. Cross one leg over the other thigh, hold the thigh with both hands and pull it towards your chest. Change legs.\n\n'
        'Back of the thigh: lie on your back and raise one leg. Hold it below the knee and gently pull it towards you, keeping it straight. Change legs.\n\n'
        'Inner thigh: sit with a straight back and put the soles of your feet together, holding your feet.\n\n'
        'With an injury, a medical condition or a pregnancy, ask a physiotherapist or doctor which stretches suit you.',
    ['nhs-stretch'],
  ),
  Article(
    'balanced-plate',
    'What a balanced day of food looks like',
    ['balanced diet', 'balanced', 'healthy diet', 'healthy food', 'eat healthy', 'healthy eating', 'my plate', 'cereals', 'millets', 'pulses'],
    'ICMR-NIN\'s model plate for about 2,000 kcal a day, as raw weights: cereals and millets 250 g, pulses 85 g, vegetables '
        'including leafy greens 400 g (potato not counted), fruit 100 g, milk or curd 300 ml, nuts and seeds 35 g, and oils and fats 27 g. '
        'Eggs, fish or meat can replace part of the pulses.\n\n'
        'Your own needs may be higher or lower than 2,000 kcal: see your daily plan.',
    ['icmr-plate'],
  ),
  Article(
    'fruit-veg-fibre',
    'Fruit, vegetables and fibre',
    ['fruit', 'fruits', 'vegetable', 'vegetables', 'veggies', 'fibre', 'fiber', 'constipation', 'salad'],
    'WHO advises everyone over 10 to eat at least 400 g of fruit and vegetables a day, not counting potatoes and other starchy roots, '
        'and at least 25 g of natural fibre. Whole grains, pulses, vegetables, fruit and nuts all give fibre. '
        'ICMR-NIN\'s plate goes a little higher: 400 g of vegetables and 100 g of fruit. '
        'Constipation that lasts, or comes with pain or blood, needs a doctor.',
    ['who-diet', 'icmr-plate'],
  ),
  Article(
    'fats-oils',
    'Oils, ghee and other fats',
    ['dietary fat', 'dietary fats', 'cooking oil', 'cooking oils', 'which oil', 'saturated', 'trans fat', 'vanaspati', 'cholesterol', 'fried'],
    'WHO advises adults to keep total fat to 30% of energy or less, with less than 10% from saturated fat (such as butter, ghee, palm and coconut oil) '
        'and less than 1% from trans fat. Industrial trans fat is best avoided completely. '
        'ICMR-NIN\'s plate has about 27 g of oils and fats a day and suggests using different cooking oils.\n\n'
        'If you have high cholesterol, follow your doctor\'s advice.',
    ['who-diet', 'icmr-plate'],
  ),
  Article(
    'sleep-tips',
    'Tips for better sleep',
    ['sleep better', 'better sleep', 'sleep tips', 'cannot sleep', 'can\'t sleep', 'cant sleep', 'fall asleep', 'insomnia', 'improve my sleep', 'improve sleep'],
    'Go to bed and get up at the same time every day, weekends too. Keep the bedroom quiet, dark and at a comfortable temperature, '
        'and keep screens out of it. Avoid large meals, caffeine and alcohol before bed. Being active during the day helps you fall asleep at night.\n\n'
        'If you often cannot sleep, or you are always tired after enough hours, please see a doctor.',
    ['cdc-sleep'],
  ),
  Article(
    'safety',
    'When to see a doctor',
    ['doctor', 'pain', 'chest', 'dizzy', 'faint', 'emergency', 'injury', 'symptom'],
    'Stop exercising and get medical help right away if you have chest pain '
        'or pressure, severe breathlessness, fainting, or sudden dizziness. '
        'NadavaRa is a fitness tracker and general information tool. It is '
        'not a medical device and cannot diagnose, treat or replace advice '
        'from a doctor or dietitian.',
    ['who-pa'],
  ),
];
