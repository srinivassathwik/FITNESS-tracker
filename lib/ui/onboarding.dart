import 'package:material_ui/material_ui.dart';

import '../data/controller.dart';
import '../domain/profile.dart';
import 'profile_form.dart';
import 'theme.dart';
import 'widgets.dart';

/// First-run flow: welcome -> profile -> step goal and turn on counting.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, required this.c});
  final AppController c;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  int _step = 0;
  UserProfile? _profile;
  int _goal = 8000;
  bool _busy = false;
  String? _message;

  Future<void> _finish({required bool turnOn}) async {
    if (_busy || _profile == null) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      await widget.c.completeOnboarding(_profile!, _goal);
      if (turnOn) {
        final r = await widget.c.setTracking(true);
        if (r != StartResult.started && mounted) {
          // Profile is saved; the app opens and explains the problem there.
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _message = 'Something went wrong while saving. Please try again.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              for (var i = 0; i < 3; i++)
                Expanded(
                  child: Container(
                    height: 4,
                    margin: EdgeInsets.only(right: i < 2 ? 6 : 0),
                    decoration: BoxDecoration(
                      color: i <= _step ? p.accent : p.line,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
            ]),
            const SizedBox(height: 24),
            if (_step == 0) _welcome(p),
            if (_step == 1) _profileStep(p),
            if (_step == 2) _goalStep(p),
          ]),
        ),
      ),
    );
  }

  Widget _welcome(Pal p) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Center(child: AppLogo(size: 96)),
        const SizedBox(height: 20),
        Text('Welcome to NadavaRa',
            style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: p.text)),
        const SizedBox(height: 8),
        Text('A free step tracker with a built-in health and food coach. '
            'Every chart and every plan is free, forever.',
            style: TextStyle(fontSize: 16, color: p.muted, height: 1.4)),
        const SizedBox(height: 20),
        _point(p, Icons.phone_android, 'Your data stays on this phone',
            'There is no account, no cloud and no internet access at all.'),
        _point(p, Icons.toggle_on_outlined, 'You are in control',
            'Turn step counting on or off with one switch, right inside the app.'),
        _point(p, Icons.menu_book_outlined, 'Works offline',
            'Health and food advice is built in, with sources. No internet needed.'),
        const SizedBox(height: 20),
        SizedBox(width: double.infinity, child: FilledButton(onPressed: () => setState(() => _step = 1), child: const Text('Get started'))),
      ]);

  Widget _point(Pal p, IconData i, String t, String s) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: p.accentSoft, borderRadius: BorderRadius.circular(12)),
            child: Icon(i, color: p.accent),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(t, style: TextStyle(fontWeight: FontWeight.w700, color: p.text, fontSize: 16)),
              const SizedBox(height: 2),
              Text(s, style: TextStyle(color: p.muted, height: 1.35)),
            ]),
          ),
        ]),
      );

  Widget _profileStep(Pal p) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('About you', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: p.text)),
        const SizedBox(height: 6),
        Text('Used only on this phone, to make your distance, calories and food plan fit your body.',
            style: TextStyle(color: p.muted, height: 1.4)),
        const SizedBox(height: 18),
        ProfileForm(
          now: widget.c.now,
          submitLabel: 'Continue',
          onSubmit: (pr) => setState(() {
            _profile = pr;
            _step = 2;
          }),
        ),
      ]);

  Widget _goalStep(Pal p) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('Daily step goal', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: p.text)),
      const SizedBox(height: 6),
      Text('Research suggests about 7,000 steps a day already gives most of the health benefit. '
          'You can change this any time, and the app will suggest a goal from your own history.',
          style: TextStyle(color: p.muted, height: 1.4)),
      const SizedBox(height: 18),
      AppCard(
        child: Row(children: [
          IconButton.filledTonal(
            tooltip: 'Lower goal by 500 steps',
            onPressed: _goal > 1000 ? () => setState(() => _goal -= 500) : null,
            icon: const Icon(Icons.remove),
          ),
          Expanded(
            child: Column(children: [
              Text(fmtInt(_goal),
                  style: TextStyle(fontSize: 36, fontWeight: FontWeight.w800, color: p.text)),
              Text('steps a day', style: TextStyle(color: p.muted)),
            ]),
          ),
          IconButton.filledTonal(
            tooltip: 'Raise goal by 500 steps',
            onPressed: _goal < 30000 ? () => setState(() => _goal += 500) : null,
            icon: const Icon(Icons.add),
          ),
        ]),
      ),
      const SizedBox(height: 16),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(Icons.info_outline, color: p.accent),
            const SizedBox(width: 8),
            Text('What happens next', style: TextStyle(fontWeight: FontWeight.w700, color: p.text)),
          ]),
          const SizedBox(height: 8),
          Text('When you turn counting on, Android shows a short pop-up asking to allow '
              '"Physical activity". Tap Allow. A small notification stays while counting is on; '
              'Android requires this for any app that counts in the background. '
              'You can switch counting off here at any time.',
              style: TextStyle(color: p.muted, height: 1.4)),
        ]),
      ),
      if (_message != null) ...[
        const SizedBox(height: 12),
        ErrorCard(title: 'Could not finish', message: _message!, actionLabel: 'Try again', onAction: () => _finish(turnOn: true)),
      ],
      const SizedBox(height: 16),
      SizedBox(
        width: double.infinity,
        child: FilledButton(
          onPressed: _busy ? null : () => _finish(turnOn: true),
          child: Text(_busy ? 'Please wait...' : 'Turn on step counting'),
        ),
      ),
      const SizedBox(height: 8),
      SizedBox(
        width: double.infinity,
        child: TextButton(onPressed: _busy ? null : () => _finish(turnOn: false), child: const Text('Not now')),
      ),
    ]);
  }
}
