import 'package:material_ui/material_ui.dart';

import '../data/controller.dart';
import 'theme.dart';

/// Tells the person what happened after they tried to switch counting on.
Future<void> showStartResult(BuildContext context, AppController c, StartResult r) async {
  final p = Pal.of(context);
  switch (r) {
    case StartResult.started:
      return;
    case StartResult.noSensor:
      return _info(context, 'No step counter on this phone',
          'This phone does not have a built-in step counter, so NadavaRa cannot count steps all day. '
          'Workouts with GPS still work.');
    case StartResult.permissionDenied:
      return _info(context, 'Permission needed',
          'Step counting needs the "Physical activity" permission. Tap the switch again and choose Allow.');
    case StartResult.permissionBlocked:
      final open = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: p.surface,
          title: const Text('Allow physical activity'),
          content: const Text('Android will not show the pop-up again. '
              'Open the app settings, choose Permissions, then Physical activity, then Allow.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Not now')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Open settings')),
          ],
        ),
      );
      if (open == true) await c.tracker.openAppSettings();
      return;
    case StartResult.failed:
      return _info(context, 'Could not start counting',
          'Something stopped step counting from starting. Please try again. If it keeps happening, restart the phone.');
  }
}

Future<void> _info(BuildContext context, String title, String message) {
  final p = Pal.of(context);
  return showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: p.surface,
      title: Text(title),
      content: Text(message),
      actions: [FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK'))],
    ),
  );
}

void toast(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

const dayInitials = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
const monthShort = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
const weekdayShort = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

String prettyDate(DateTime d) => '${weekdayShort[d.weekday - 1]}, ${d.day} ${monthShort[d.month - 1]}';
