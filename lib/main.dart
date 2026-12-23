import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'data/controller.dart';
import 'data/db.dart';
import 'platform/tracker.dart';
import 'ui/coach_screen.dart';
import 'ui/onboarding.dart';
import 'ui/sleep_screen.dart';
import 'ui/theme.dart';
import 'ui/today.dart';
import 'ui/trends.dart';
import 'ui/widgets.dart';
import 'ui/workout_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Any unexpected error is shown as a calm message instead of a red screen.
  ErrorWidget.builder = (details) => const Material(
        child: Center(
            child: Padding(
                padding: EdgeInsets.all(24),
                child: Text('Something went wrong on this screen. Please go back and try again.',
                    textAlign: TextAlign.center))),
      );
  FlutterError.onError = (d) => FlutterError.presentError(d);
  runApp(const BootApp());
}

/// Opens the database, then shows the app. If that fails, shows a clear error.
class BootApp extends StatefulWidget {
  const BootApp({super.key});
  @override
  State<BootApp> createState() => _BootAppState();
}

class _BootAppState extends State<BootApp> {
  AppController? _c;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _open();
  }

  Future<void> _open() async {
    setState(() => _error = null);
    try {
      final dir = await getDatabasesPath();
      final db = await AppDb.open(p.join(dir, 'nadavara.db'));
      final c = AppController(db, AndroidTracker());
      await c.init();
      if (mounted) setState(() => _c = c);
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = _c;
    if (c == null) {
      return MaterialApp(
        title: 'NadavaRa',
        theme: Pal.light.theme(Brightness.light),
        darkTheme: Pal.dark.theme(Brightness.dark),
        home: Scaffold(
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: _error == null
                  ? const Column(mainAxisSize: MainAxisSize.min, children: [AppLogo(size: 88), SizedBox(height: 16), CircularProgressIndicator()])
                  : ErrorCard(
                      title: 'NadavaRa could not open its storage',
                      message: 'Your phone may be low on space. Free some space and try again. Your data was not changed.',
                      actionLabel: 'Try again',
                      onAction: _open,
                    ),
            ),
          ),
        ),
      );
    }
    return NadavaraApp(c: c);
  }
}

class NadavaraApp extends StatelessWidget {
  const NadavaraApp({super.key, required this.c});
  final AppController c;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) => MaterialApp(
        title: 'NadavaRa',
        debugShowCheckedModeBanner: false,
        theme: Pal.light.theme(Brightness.light),
        darkTheme: Pal.dark.theme(Brightness.dark),
        themeMode: switch (c.themeMode) {
          'light' => ThemeMode.light,
          'dark' => ThemeMode.dark,
          _ => ThemeMode.system,
        },
        home: c.onboardingDone ? Shell(c: c) : OnboardingScreen(c: c),
      ),
    );
  }
}

class Shell extends StatefulWidget {
  const Shell({super.key, required this.c});
  final AppController c;
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> with WidgetsBindingObserver {
  int _tab = 0;
  Timer? _live; // keeps the step number moving while the Today screen is open

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _startLive();
  }

  void _startLive() {
    _live?.cancel();
    _live = Timer.periodic(const Duration(seconds: 5), (_) {
      if (_tab == 0) widget.c.refreshSteps();
    });
  }

  @override
  void dispose() {
    _live?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) {
      widget.c.sync();
      widget.c.refreshPermissions();
      _startLive();
    } else {
      _live?.cancel(); // no work while the app is not on screen
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final pages = [
      TodayScreen(c: c),
      TrendsScreen(c: c),
      WorkoutScreen(c: c),
      SleepScreen(c: c),
      CoachScreen(c: c),
    ];
    return Scaffold(
      body: IndexedStack(index: _tab, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Today'),
          NavigationDestination(icon: Icon(Icons.bar_chart_outlined), selectedIcon: Icon(Icons.bar_chart), label: 'Trends'),
          NavigationDestination(icon: Icon(Icons.directions_run_outlined), selectedIcon: Icon(Icons.directions_run), label: 'Workout'),
          NavigationDestination(icon: Icon(Icons.bedtime_outlined), selectedIcon: Icon(Icons.bedtime), label: 'Sleep'),
          NavigationDestination(icon: Icon(Icons.restaurant_outlined), selectedIcon: Icon(Icons.restaurant), label: 'Coach'),
        ],
      ),
    );
  }
}

@visibleForTesting
Widget buildAppForTest(AppController c) => NadavaraApp(c: c);
