import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../data/controller.dart';
import '../data/db.dart';
import '../domain/health.dart';
import '../domain/step_log.dart';
import '../domain/workout.dart';
import '../platform/tracker.dart';
import 'common.dart';
import 'theme.dart';
import 'widgets.dart';

class WorkoutScreen extends StatefulWidget {
  const WorkoutScreen({super.key, required this.c});
  final AppController c;
  @override
  State<WorkoutScreen> createState() => _WorkoutScreenState();
}

class _WorkoutScreenState extends State<WorkoutScreen> {
  AppController get c => widget.c;
  WorkoutType type = workoutTypes.first;
  bool running = false;
  WorkoutTracker? wt;
  StreamSubscription<GpsPoint>? sub;
  Timer? timer;
  int startMs = 0;
  int elapsed = 0;
  int? startCounter;
  String? error;
  bool gotFix = false;
  bool starting = false; // ignores a second tap while permissions are checked
  bool useGps = true; // fixed when a workout starts

  @override
  void dispose() {
    sub?.cancel();
    timer?.cancel();
    super.dispose();
  }

  Future<void> _start() async {
    if (starting || running) return;
    starting = true;
    try {
      await _begin();
    } finally {
      starting = false;
    }
  }

  Future<void> _begin() async {
    setState(() => error = null);
    useGps = c.sense['gps'] ?? true;
    if (!useGps) return _startWithoutGps();
    var perm = await c.tracker.permission('location');
    if (perm != Perm.granted) perm = await c.tracker.requestPermission('location');
    if (!mounted) return;
    if (perm == Perm.blocked) {
      setState(() => error = 'Location is blocked. Open the app settings, choose Permissions, then Location, then Allow while using the app.');
      return;
    }
    if (perm != Perm.granted) {
      setState(() => error = 'Location permission is needed to measure distance. Tap Start to try again.');
      return;
    }
    wt = WorkoutTracker(type);
    startMs = DateTime.now().millisecondsSinceEpoch;
    elapsed = 0;
    gotFix = false;
    startCounter = await c.tracker.currentCounter();
    c.setGpsRecording(true);
    sub = c.tracker.gps().listen(
      (pt) {
        final used = wt!.add(pt);
        if (used || !gotFix) {
          setState(() => gotFix = true);
        } else {
          setState(() {});
        }
      },
      onError: (Object e) {
        _stopStreams();
        setState(() {
          running = false;
          error = e is TrackerError && e.code == 'gps_off'
              ? 'GPS is turned off. Turn on Location in the phone quick settings, then tap Start.'
              : 'GPS stopped working: ${e is TrackerError ? e.message : 'unknown problem'}. Your workout was not saved.';
        });
      },
    );
    timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => elapsed = (DateTime.now().millisecondsSinceEpoch - startMs) ~/ 1000);
    });
    setState(() => running = true);
  }

  /// GPS is switched off in Settings: time and steps only, no location is used.
  Future<void> _startWithoutGps() async {
    if (await c.tracker.permission('activity') != Perm.granted) {
      await c.tracker.requestPermission('activity'); // needed to read the step counter
    }
    startCounter = await c.tracker.currentCounter();
    if (!mounted) return;
    wt = WorkoutTracker(type);
    startMs = DateTime.now().millisecondsSinceEpoch;
    elapsed = 0;
    gotFix = false;
    timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => elapsed = (DateTime.now().millisecondsSinceEpoch - startMs) ~/ 1000);
    });
    setState(() => running = true);
  }

  void _stopStreams() {
    c.setGpsRecording(false);
    sub?.cancel();
    sub = null;
    timer?.cancel();
    timer = null;
  }

  Future<void> _finish() async {
    _stopStreams();
    final w = wt!;
    final dur = (DateTime.now().millisecondsSinceEpoch - startMs) ~/ 1000;
    setState(() => running = false);
    if (!useGps && dur < 30) {
      setState(() => error = 'That workout was too short to save (under 30 seconds).');
      return;
    }
    if (useGps && (w.distanceM < 20 || dur < 30)) {
      setState(() => error = 'That workout was too short to save (under 20 m or 30 seconds).');
      return;
    }
    var steps = 0;
    final end = await c.tracker.currentCounter();
    if (end != null && startCounter != null && end >= startCounter!) steps = end - startCounter!;
    final most = (maxStepsPerSecond * dur).floor(); // no one is faster: a sensor hiccup
    if (steps > most) steps = most;
    final prof = c.profile;
    // Without GPS the distance comes from steps, which makes no sense on a bicycle.
    final distanceM = useGps
        ? w.distanceM
        : (prof == null || type.id == 'cycle' ? 0.0 : distanceKm(steps, prof) * 1000);
    final kcal = prof == null ? 0.0 : workoutKcal(type: type, weightKg: prof.weightKg, durationS: dur);
    await c.addWorkout(WorkoutRecord(
      startMs: startMs,
      endMs: startMs + dur * 1000,
      type: type.id,
      distanceM: distanceM,
      steps: steps,
      kcal: kcal,
      route: w.route,
    ));
    if (mounted) toast(context, 'Workout saved.');
  }

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final w = wt;
    return Scaffold(
      appBar: AppBar(title: const Text('Workout')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          if (error != null) ...[
            ErrorCard(
              title: 'Workout problem',
              message: error!,
              actionLabel: error!.contains('blocked') ? 'Open settings' : null,
              onAction: error!.contains('blocked') ? c.tracker.openAppSettings : null,
            ),
            const SizedBox(height: 12),
          ],
          Wrap(spacing: 8, children: [
            for (final t in workoutTypes)
              ChoiceChip(
                label: Text(t.label),
                selected: type == t,
                onSelected: running ? null : (_) => setState(() => type = t),
              ),
          ]),
          const SizedBox(height: 12),
          AppCard(
            child: Column(children: [
              Text(formatDuration(elapsed),
                  style: TextStyle(fontSize: 56, fontWeight: FontWeight.w800, letterSpacing: -1.5, color: p.text)),
              Text(running ? (gotFix || !useGps ? 'Recording ${type.label.toLowerCase()}' : 'Waiting for GPS. Go outside for a clear sky.') : 'Ready',
                  style: TextStyle(color: p.muted)),
              if (!(running ? useGps : (c.sense['gps'] ?? true))) ...[
                const SizedBox(height: 4),
                Text(
                    running && startCounter == null
                        ? 'GPS is off and steps are not available, so only time is recorded.'
                        : 'GPS is off in Settings. Time and steps are recorded, without a route.',
                    textAlign: TextAlign.center, style: TextStyle(color: p.muted, fontSize: 13)),
              ],
              const SizedBox(height: 16),
              Row(children: [
                _M(label: 'Distance', value: ((w?.distanceM ?? 0) / 1000).toStringAsFixed(2), unit: 'km'),
                _M(label: 'Pace', value: formatPace(w?.paceSecPerKm(elapsed)), unit: 'min/km'),
                _M(
                    label: 'Energy',
                    value: fmtInt(c.profile == null ? 0 : workoutKcal(type: type, weightKg: c.profile!.weightKg, durationS: elapsed)),
                    unit: 'kcal'),
              ]),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: running
                    ? FilledButton.icon(
                        style: FilledButton.styleFrom(backgroundColor: p.bad, foregroundColor: p.onBad),
                        onPressed: _finish,
                        icon: const Icon(Icons.stop),
                        label: const Text('Finish'))
                    : FilledButton.icon(
                        onPressed: _start, icon: const Icon(Icons.play_arrow), label: const Text('Start')),
              ),
            ]),
          ),
          const SizedBox(height: 16),
          Text('History', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, letterSpacing: -0.2, color: p.text)),
          const SizedBox(height: 8),
          if (c.workouts.isEmpty)
            const EmptyCard(
              icon: Icons.directions_run,
              title: 'No workouts yet',
              message: 'Pick an activity and tap Start. NadavaRa records time, distance, pace and your route using GPS, '
                  'with no internet needed.',
            )
          else
            for (final x in c.workouts) _WorkoutTile(c: c, w: x),
        ],
      ),
    );
  }
}

class _M extends StatelessWidget {
  const _M({required this.label, required this.value, required this.unit});
  final String label, value, unit;
  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    return Expanded(
      child: Column(children: [
        Text(label, style: TextStyle(color: p.muted, fontSize: 12)),
        Text(value, style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, letterSpacing: -0.4, color: p.text)),
        Text(unit, style: TextStyle(color: p.muted, fontSize: 12)),
      ]),
    );
  }
}

class _WorkoutTile extends StatelessWidget {
  const _WorkoutTile({required this.c, required this.w});
  final AppController c;
  final WorkoutRecord w;
  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final t = workoutTypeById(w.type);
    final d = DateTime.fromMillisecondsSinceEpoch(w.startMs);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: AppCard(
        onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => WorkoutDetail(c: c, w: w))),
        child: Row(children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(color: p.accentSoft, shape: BoxShape.circle),
            child: Icon(_icon(w.type), color: p.accent),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${t.label}, ${(w.distanceM / 1000).toStringAsFixed(2)} km',
                  style: TextStyle(fontWeight: FontWeight.w700, color: p.text)),
              Text('${prettyDate(d)} · ${formatDuration(w.durationS)}', style: TextStyle(color: p.muted)),
            ]),
          ),
          Icon(Icons.chevron_right, color: p.muted),
        ]),
      ),
    );
  }
}

IconData _icon(String id) => switch (id) {
      'run' => Icons.directions_run,
      'cycle' => Icons.directions_bike,
      'hike' => Icons.terrain,
      _ => Icons.directions_walk,
    };

class WorkoutDetail extends StatelessWidget {
  const WorkoutDetail({super.key, required this.c, required this.w});
  final AppController c;
  final WorkoutRecord w;
  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final t = workoutTypeById(w.type);
    final pace = w.distanceM < 100 ? null : w.durationS / (w.distanceM / 1000);
    return Scaffold(
      appBar: AppBar(title: Text(t.label)),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        RouteView(route: w.route, height: 220),
        const SizedBox(height: 12),
        AppCard(
          child: Column(children: [
            Row(children: [
              _M(label: 'Distance', value: (w.distanceM / 1000).toStringAsFixed(2), unit: 'km'),
              _M(label: 'Time', value: formatDuration(w.durationS), unit: ''),
              _M(label: 'Pace', value: formatPace(pace), unit: 'min/km'),
            ]),
            const SizedBox(height: 12),
            Row(children: [
              _M(label: 'Energy', value: fmtInt(w.kcal), unit: 'kcal'),
              _M(label: 'Steps', value: w.steps == 0 ? '--' : fmtInt(w.steps), unit: ''),
              const Expanded(child: SizedBox()),
            ]),
          ]),
        ),
        const SizedBox(height: 16),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(foregroundColor: p.bad),
          icon: const Icon(Icons.delete_outline),
          label: const Text('Delete this workout'),
          onPressed: () async {
            final ok = await showDialog<bool>(
              context: context,
              builder: (ctx) => AlertDialog(
                backgroundColor: p.surface,
                title: const Text('Delete this workout?'),
                content: const Text('This removes the workout from your phone. It cannot be undone.'),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Keep it')),
                  FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: p.bad, foregroundColor: p.onBad),
                      onPressed: () => Navigator.pop(ctx, true),
                      child: const Text('Delete workout')),
                ],
              ),
            );
            if (ok == true && w.id != null) {
              await c.deleteWorkout(w.id!);
              if (context.mounted) Navigator.pop(context);
            }
          },
        ),
      ]),
    );
  }
}
