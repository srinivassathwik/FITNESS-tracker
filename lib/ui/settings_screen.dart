import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../data/controller.dart';
import '../domain/insights.dart';
import '../domain/step_detector.dart';
import '../platform/tracker.dart';
import 'about_screen.dart';
import 'common.dart';
import 'profile_form.dart';
import 'sensors_screen.dart';
import 'theme.dart';
import 'widgets.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.c});
  final AppController c;

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) => Scaffold(
        appBar: AppBar(title: const Text('Settings')),
        body: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 32), children: [
          _Section('Step counting'),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(children: [
              SwitchListTile(
                title: const Text('Count my steps'),
                subtitle: Text(c.trackingOn
                    ? 'On. Counts in the background.'
                    : 'Off. Nothing is counted while this is off.'),
                value: c.trackingOn,
                onChanged: c.hasStepSensor
                    ? (v) async {
                        final r = await c.setTracking(v);
                        if (v && context.mounted) await showStartResult(context, c, r);
                      }
                    : null,
              ),
              Divider(height: 1, color: p.line),
              ListTile(
                leading: const Icon(Icons.verified_outlined),
                title: const Text('Check accuracy'),
                subtitle: const Text('Walk a short distance to tune your stride length'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => CalibrateScreen(c: c))),
              ),
              Divider(height: 1, color: p.line),
              ListTile(
                leading: const Icon(Icons.battery_saver_outlined),
                title: const Text('Keep counting in the background'),
                subtitle: Text(c.batteryOk ? 'Allowed' : 'Tap to stop the phone from putting the app to sleep'),
                trailing: c.batteryOk ? Icon(Icons.check_circle, color: p.good) : const Icon(Icons.chevron_right),
                onTap: c.batteryOk
                    ? null
                    : () async {
                        await c.tracker.requestBatteryUnrestricted();
                        await c.refreshPermissions();
                      },
              ),
            ]),
          ),
          _Section('Daily goal'),
          AppCard(
            child: Column(children: [
              Row(children: [
                IconButton.filledTonal(
                    tooltip: 'Lower goal by 500 steps',
                    onPressed: () => c.setGoal(c.goal - 500),
                    icon: const Icon(Icons.remove)),
                Expanded(
                    child: Column(children: [
                  Text(fmtInt(c.goal), style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: p.text)),
                  Text('steps a day', style: TextStyle(color: p.muted)),
                ])),
                IconButton.filledTonal(
                    tooltip: 'Raise goal by 500 steps',
                    onPressed: () => c.setGoal(c.goal + 500),
                    icon: const Icon(Icons.add)),
              ]),
              if (c.suggestedGoal != null && c.suggestedGoal != c.goal)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: TextButton(
                      onPressed: () => c.setGoal(c.suggestedGoal!),
                      child: Text('Use suggested goal: ${fmtInt(c.suggestedGoal!)}')),
                ),
            ]),
          ),
          _Section('You'),
          AppCard(
            padding: EdgeInsets.zero,
            child: ListTile(
              leading: const Icon(Icons.person_outline),
              title: Text(c.profile?.name.isNotEmpty == true ? c.profile!.name : 'Profile'),
              subtitle: Text(c.profile == null
                  ? 'Not set up'
                  : '${c.profile!.heightCm.round()} cm · ${c.profile!.weightKg.toStringAsFixed(c.profile!.weightKg % 1 == 0 ? 0 : 1)} kg'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => EditProfileScreen(c: c))),
            ),
          ),
          _Section('Look'),
          AppCard(
            child: SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'system', label: Text('Auto'), icon: Icon(Icons.brightness_auto)),
                ButtonSegment(value: 'light', label: Text('Light'), icon: Icon(Icons.light_mode)),
                ButtonSegment(value: 'dark', label: Text('Dark'), icon: Icon(Icons.dark_mode)),
              ],
              selected: {c.themeMode},
              onSelectionChanged: (s) => c.setThemeMode(s.first),
            ),
          ),
          _Section('Sensors'),
          AppCard(
            padding: EdgeInsets.zero,
            child: ListTile(
              leading: const Icon(Icons.sensors),
              title: const Text('Sensors and battery'),
              subtitle: const Text('What each sensor does, switch them on or off, see battery use'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => SensorsScreen(c: c))),
            ),
          ),
          _Section('Your data'),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(children: [
              ListTile(
                leading: const Icon(Icons.ios_share),
                title: const Text('Export my data (CSV)'),
                subtitle: const Text('Save or send a copy yourself'),
                onTap: () async {
                  try {
                    await c.exportData();
                  } catch (e) {
                    if (context.mounted) toast(context, 'Could not export: ${e is TrackerError ? e.message : 'try again'}');
                  }
                },
              ),
              Divider(height: 1, color: p.line),
              ListTile(
                leading: Icon(Icons.delete_outline, color: p.bad),
                title: Text('Delete all my data', style: TextStyle(color: p.bad)),
                subtitle: const Text('Removes everything from this phone'),
                onTap: () => _confirmErase(context),
              ),
            ]),
          ),
          _Section('About'),
          AppCard(
            padding: EdgeInsets.zero,
            child: ListTile(
              leading: const Icon(Icons.verified_user_outlined),
              title: const Text('Safety and how it works'),
              subtitle: const Text('Privacy, permissions, sensors and common questions'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => AboutScreen(c: c))),
            ),
          ),
          const SizedBox(height: 10),
          AppCard(
            child: Text(
              'NadavaRa 1.1\n\n'
              'All your data stays on this phone. This app has no internet permission, no account and no ads, '
              'and Android cloud backup is turned off for it. To keep a copy, use Export.\n\n'
              'NadavaRa gives general fitness and nutrition information. It is not a medical device and does not '
              'replace a doctor or dietitian.',
              style: TextStyle(color: p.muted, height: 1.45),
            ),
          ),
        ]),
      ),
    );
  }

  Future<void> _confirmErase(BuildContext context) async {
    final p = Pal.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: p.surface,
        title: const Text('Delete all my data?'),
        content: const Text('This removes your profile, steps, workouts, sleep and weight from this phone. '
            'It cannot be undone. Export first if you want a copy.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Keep my data')),
          FilledButton(
              style: FilledButton.styleFrom(backgroundColor: p.bad, foregroundColor: p.onBad),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Delete everything')),
        ],
      ),
    );
    if (ok == true) {
      await c.eraseAll();
      if (context.mounted) Navigator.of(context).popUntil((r) => r.isFirst);
    }
  }
}

class _Section extends StatelessWidget {
  const _Section(this.t);
  final String t;
  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
      child: Text(t, style: TextStyle(fontWeight: FontWeight.w700, color: p.muted, letterSpacing: 0.3)),
    );
  }
}

class EditProfileScreen extends StatelessWidget {
  const EditProfileScreen({super.key, required this.c});
  final AppController c;
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Your profile')),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: ProfileForm(
            initial: c.profile,
            now: c.now,
            submitLabel: 'Save',
            onSubmit: (pr) async {
              await c.updateProfile(pr);
              if (context.mounted) {
                toast(context, 'Profile saved.');
                Navigator.pop(context);
              }
            },
          ),
        ),
      );
}

/// Walk a known distance. Compares the phone's counter with our own motion
/// detector and measures the stride length.
class CalibrateScreen extends StatefulWidget {
  const CalibrateScreen({super.key, required this.c});
  final AppController c;
  @override
  State<CalibrateScreen> createState() => _CalibrateScreenState();
}

class _CalibrateScreenState extends State<CalibrateScreen> {
  AppController get c => widget.c;
  final _det = StepDetector();
  StreamSubscription<AccelSample>? _sub;
  bool walking = false;
  int? startCounter;
  int meters = 20;
  String? error;
  _Result? result;
  int liveSteps = 0;

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  Future<void> _start() async {
    if (!c.hasAccelerometer) {
      setState(() => error = 'This phone has no motion sensor, so the check cannot run.');
      return;
    }
    _det.reset();
    startCounter = await c.tracker.currentCounter();
    _sub = c.tracker.accelerometer().listen(
      (s) {
        _det.addSample(s.t, s.x, s.y, s.z);
        if (_det.steps != liveSteps) setState(() => liveSteps = _det.steps);
      },
      onError: (Object e) {
        _sub?.cancel();
        setState(() {
          walking = false;
          error = 'The motion sensor stopped: ${e is TrackerError ? e.message : 'unknown problem'}. Please try again.';
        });
      },
    );
    setState(() {
      walking = true;
      error = null;
      result = null;
      liveSteps = 0;
    });
  }

  Future<void> _finish() async {
    await _sub?.cancel();
    _sub = null;
    final end = await c.tracker.currentCounter();
    final hw = (end != null && startCounter != null && end >= startCounter!) ? end - startCounter! : null;
    final det = _det.steps;
    final stride = strideFromCalibration(meters: meters.toDouble(), steps: det);
    setState(() {
      walking = false;
      if (det < 10) {
        error = 'We saw only $det steps. Walk at least $meters metres at a normal pace and try again.';
        return;
      }
      result = _Result(
        det: det,
        hw: hw,
        stride: stride,
        confidence: hw == null ? null : confidenceFrom(hardware: hw, detector: det),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final r = result;
    return Scaffold(
      appBar: AppBar(title: const Text('Check accuracy')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        AppCard(
          child: Text(
            'Measure out $meters metres (about ${(meters / 0.75).round()} normal steps), hold the phone the way you usually carry it, '
            'tap Start, walk the distance at your normal pace, then tap Finish.',
            style: TextStyle(color: p.text, height: 1.45),
          ),
        ),
        const SizedBox(height: 12),
        if (error != null) ErrorCard(title: 'Check did not finish', message: error!),
        if (error != null) const SizedBox(height: 12),
        AppCard(
          child: Column(children: [
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              IconButton.filledTonal(
                  tooltip: 'Shorter distance',
                  onPressed: walking || meters <= 10 ? null : () => setState(() => meters -= 5),
                  icon: const Icon(Icons.remove)),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Text('$meters m', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: p.text)),
              ),
              IconButton.filledTonal(
                  tooltip: 'Longer distance',
                  onPressed: walking || meters >= 100 ? null : () => setState(() => meters += 5),
                  icon: const Icon(Icons.add)),
            ]),
            const SizedBox(height: 12),
            if (walking) Text('Steps seen: $liveSteps', style: TextStyle(color: p.muted, fontSize: 16)),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: walking
                  ? FilledButton(onPressed: _finish, child: const Text('Finish'))
                  : FilledButton(onPressed: _start, child: Text(r == null ? 'Start walking' : 'Walk again')),
            ),
          ]),
        ),
        if (r != null) ...[
          const SizedBox(height: 12),
          AppCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Result', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: p.text)),
              const SizedBox(height: 8),
              Text('Motion check counted ${r.det} steps.', style: TextStyle(color: p.text)),
              Text(r.hw == null ? 'The phone\'s own counter did not answer.' : 'The phone\'s own counter counted ${r.hw} steps.',
                  style: TextStyle(color: p.text)),
              const SizedBox(height: 8),
              if (r.confidence != null)
                Pill(
                  icon: Icons.verified_outlined,
                  text: switch (r.confidence!) {
                    Confidence.high => 'Accuracy: High',
                    Confidence.medium => 'Accuracy: Medium',
                    Confidence.low => 'Accuracy: Low',
                  },
                  color: switch (r.confidence!) {
                    Confidence.high => p.good,
                    Confidence.medium => p.warn,
                    Confidence.low => p.bad,
                  },
                ),
              const SizedBox(height: 8),
              Text(
                r.stride == null
                    ? 'The stride length from this walk looked unrealistic, so it was not saved. Try again at a normal pace.'
                    : 'Your stride is about ${r.stride!.round()} cm. This makes your distance more accurate.',
                style: TextStyle(color: p.muted, height: 1.4),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () async {
                    if (r.stride != null) await c.saveCalibration(r.stride!);
                    if (r.confidence != null) await c.saveConfidence(r.confidence!);
                    if (context.mounted) {
                      toast(context, 'Saved.');
                      Navigator.pop(context);
                    }
                  },
                  child: const Text('Save result'),
                ),
              ),
            ]),
          ),
        ],
        const SizedBox(height: 12),
        AppCard(
          padding: EdgeInsets.zero,
          child: ListTile(
            leading: const Icon(Icons.fact_check_outlined),
            title: const Text('Share step report'),
            subtitle: const Text('Steps look wrong? This file shows how they were counted. It holds only step numbers and times.'),
            trailing: const Icon(Icons.ios_share),
            onTap: c.shareStepReport,
          ),
        ),
      ]),
    );
  }
}

class _Result {
  _Result({required this.det, required this.hw, required this.stride, required this.confidence});
  final int det;
  final int? hw;
  final double? stride;
  final Confidence? confidence;
}
