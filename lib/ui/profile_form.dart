import 'package:material_ui/material_ui.dart';

import '../domain/profile.dart';
import 'theme.dart';

/// Used by onboarding and by "Edit profile". Validates before saving.
class ProfileForm extends StatefulWidget {
  const ProfileForm({super.key, this.initial, required this.submitLabel, required this.onSubmit, required this.now});
  final UserProfile? initial;
  final String submitLabel;
  final void Function(UserProfile) onSubmit;
  final DateTime now;

  @override
  State<ProfileForm> createState() => _ProfileFormState();
}

class _ProfileFormState extends State<ProfileForm> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _height;
  late final TextEditingController _weight;
  Sex _sex = Sex.male;
  DateTime? _birth;
  Goal _goal = Goal.maintain;
  DietPref _diet = DietPref.veg;
  bool _preg = false, _chronic = false, _ed = false;
  String? _birthError;

  @override
  void initState() {
    super.initState();
    final p = widget.initial;
    _name = TextEditingController(text: p?.name ?? '');
    _height = TextEditingController(text: p == null ? '' : _num(p.heightCm));
    _weight = TextEditingController(text: p == null ? '' : _num(p.weightKg));
    if (p != null) {
      _sex = p.sex;
      _birth = p.birthDate;
      _goal = p.goal;
      _diet = p.dietPref;
      _preg = p.flags.pregnantOrBreastfeeding;
      _chronic = p.flags.chronicCondition;
      _ed = p.flags.eatingDisorderHistory;
    }
  }

  static String _num(double v) => v == v.roundToDouble() ? v.round().toString() : v.toString();

  @override
  void dispose() {
    _name.dispose();
    _height.dispose();
    _weight.dispose();
    super.dispose();
  }

  Future<void> _pickBirth() async {
    final n = widget.now;
    final d = await showDatePicker(
      context: context,
      initialDate: _birth ?? DateTime(n.year - 25, 1, 1),
      firstDate: DateTime(n.year - ProfileLimits.maxAge - 1),
      lastDate: n,
      helpText: 'Date of birth',
    );
    if (d != null) {
      setState(() {
        _birth = d;
        _birthError = ProfileLimits.checkBirthDate(d, n);
      });
    }
  }

  void _submit() {
    final okForm = _form.currentState!.validate();
    final bErr = ProfileLimits.checkBirthDate(_birth, widget.now);
    setState(() => _birthError = bErr);
    if (!okForm || bErr != null) return;
    final p = (widget.initial ??
            UserProfile(
              name: '', sex: _sex, birthDate: _birth!, heightCm: 170, weightKg: 70,
              goal: _goal, dietPref: _diet,
            ))
        .copyWith(
      name: _name.text.trim(),
      sex: _sex,
      birthDate: _birth,
      heightCm: double.parse(_height.text.trim()),
      weightKg: double.parse(_weight.text.trim()),
      goal: _goal,
      dietPref: _diet,
      flags: HealthFlags(
          pregnantOrBreastfeeding: _preg, chronicCondition: _chronic, eatingDisorderHistory: _ed),
    );
    widget.onSubmit(p);
  }

  double? _parse(String? s) => double.tryParse((s ?? '').trim().replaceAll(',', '.'));

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final b = _birth;
    return Form(
      key: _form,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        TextFormField(
          controller: _name,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(labelText: 'Your first name'),
          validator: (v) => (v ?? '').trim().isEmpty ? 'Enter your name.' : null,
        ),
        const SizedBox(height: 16),
        Text('Sex (used for calorie maths)', style: TextStyle(color: p.muted)),
        const SizedBox(height: 6),
        SegmentedButton<Sex>(
          segments: const [
            ButtonSegment(value: Sex.male, label: Text('Male')),
            ButtonSegment(value: Sex.female, label: Text('Female')),
          ],
          selected: {_sex},
          onSelectionChanged: (s) => setState(() => _sex = s.first),
        ),
        const SizedBox(height: 16),
        InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: _pickBirth,
          child: InputDecorator(
            decoration: InputDecoration(labelText: 'Date of birth', errorText: _birthError),
            child: Text(
              b == null ? 'Tap to choose' : '${b.day}/${b.month}/${b.year}',
              style: TextStyle(color: b == null ? p.muted : p.text, fontSize: 16),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: TextFormField(
              controller: _height,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Height (cm)'),
              validator: (v) => ProfileLimits.checkHeight(_parse(v)),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: TextFormField(
              controller: _weight,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Weight (kg)'),
              validator: (v) => ProfileLimits.checkWeight(_parse(v)),
            ),
          ),
        ]),
        const SizedBox(height: 16),
        Text('Your goal', style: TextStyle(color: p.muted)),
        const SizedBox(height: 6),
        SegmentedButton<Goal>(
          segments: const [
            ButtonSegment(value: Goal.lose, label: Text('Lose')),
            ButtonSegment(value: Goal.maintain, label: Text('Maintain')),
            ButtonSegment(value: Goal.gain, label: Text('Gain')),
          ],
          selected: {_goal},
          onSelectionChanged: (s) => setState(() => _goal = s.first),
        ),
        const SizedBox(height: 16),
        Text('Food choice', style: TextStyle(color: p.muted)),
        const SizedBox(height: 6),
        SegmentedButton<DietPref>(
          segments: const [
            ButtonSegment(value: DietPref.veg, label: Text('Veg')),
            ButtonSegment(value: DietPref.eggetarian, label: Text('Egg')),
            ButtonSegment(value: DietPref.nonVeg, label: Text('Non-veg')),
          ],
          selected: {_diet},
          onSelectionChanged: (s) => setState(() => _diet = s.first),
        ),
        const SizedBox(height: 16),
        Text('Health notes (optional). Tick any that apply so the coach stays safe for you.',
            style: TextStyle(color: p.muted, height: 1.4)),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          value: _preg,
          onChanged: (v) => setState(() => _preg = v ?? false),
          title: const Text('Pregnant or breastfeeding'),
        ),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          value: _chronic,
          onChanged: (v) => setState(() => _chronic = v ?? false),
          title: const Text('A long-term health condition'),
        ),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          value: _ed,
          onChanged: (v) => setState(() => _ed = v ?? false),
          title: const Text('History of an eating disorder'),
        ),
        const SizedBox(height: 12),
        SizedBox(width: double.infinity, child: FilledButton(onPressed: _submit, child: Text(widget.submitLabel))),
      ]),
    );
  }
}
