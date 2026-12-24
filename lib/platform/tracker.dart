/// Talks to the Android side (step service, permissions, sensors, GPS).
/// [FakeTracker] replaces it in tests.
library;

import 'dart:async';

import 'package:flutter/services.dart';

import '../domain/sensor_usage.dart';
import '../domain/step_log.dart';
import '../domain/workout.dart';

enum Perm { granted, denied, blocked }

class AccelSample {
  const AccelSample(this.t, this.x, this.y, this.z);
  final double t, x, y, z;
}

class TrackerError implements Exception {
  TrackerError(this.code, this.message);
  final String code;
  final String message;
  @override
  String toString() => message;
}

abstract class Tracker {
  Future<bool> hasStepSensor();
  Future<bool> hasAccelerometer();
  Future<bool> isTracking();
  Future<void> startTracking();
  Future<void> stopTracking();
  Future<Perm> permission(String name); // activity, notifications, location
  Future<Perm> requestPermission(String name);
  Future<List<Snapshot>> readSnapshots();
  Future<void> clearSnapshots(int upToMs);
  Future<int?> currentCounter();

  /// The counter right now as a complete reading, dated [nowMs].
  Future<Snapshot?> currentReading(int nowMs);
  Future<void> openAppSettings();
  Future<bool> batteryUnrestricted();
  Future<void> requestBatteryUnrestricted();
  Future<void> shareFile(String name, String text);
  Stream<AccelSample> accelerometer();
  Stream<GpsPoint> gps();

  // ---- sleep detection signals and sensor switches -----------------------
  /// Which sensors the person has allowed: sleep, screen, motion, light.
  Future<Map<String, bool>> senseSettings();
  Future<void> setSense(String name, bool on);
  Future<List<String>> readSignals();
  Future<void> clearSignals(int upToMs);
  Future<UsageRaw> readUsage();

  /// Used by "delete all my data": forgets everything kept outside the database
  /// (step readings, signals, usage, switches and exported copies).
  Future<void> eraseSensing();
}

class AndroidTracker implements Tracker {
  static const _m = MethodChannel('app.nadavara/tracker');
  static const _accel = EventChannel('app.nadavara/accel');
  static const _gps = EventChannel('app.nadavara/gps');

  Future<T> _call<T>(String method, [Map<String, Object?>? args, T? fallback]) async {
    try {
      final r = await _m.invokeMethod<T>(method, args);
      return r ?? (fallback as T);
    } on PlatformException catch (e) {
      throw TrackerError(e.code, e.message ?? 'Something went wrong.');
    } on MissingPluginException {
      throw TrackerError('unsupported', 'This feature is only available on Android.');
    }
  }

  Perm _perm(String s) => switch (s) {
        'granted' => Perm.granted,
        'blocked' => Perm.blocked,
        _ => Perm.denied,
      };

  @override
  Future<bool> hasStepSensor() => _call<bool>('hasStepSensor', null, false);
  @override
  Future<bool> hasAccelerometer() => _call<bool>('hasAccelerometer', null, false);
  @override
  Future<bool> isTracking() => _call<bool>('isTracking', null, false);
  @override
  Future<void> startTracking() => _call<bool>('startTracking');
  @override
  Future<void> stopTracking() => _call<bool>('stopTracking');
  @override
  Future<Perm> permission(String name) async =>
      _perm(await _call<String>('permissionStatus', {'name': name}, 'denied'));
  @override
  Future<Perm> requestPermission(String name) async =>
      _perm(await _call<String>('requestPermission', {'name': name}, 'denied'));

  @override
  Future<List<Snapshot>> readSnapshots() async {
    final raw = await _call<List<Object?>>('readSnapshots', null, <Object?>[]);
    final out = <Snapshot>[];
    for (final e in raw) {
      if (e is List && e.length >= 2 && e[0] is num && e[1] is num) {
        out.add(_reading(e));
      }
    }
    return out;
  }

  /// [time, counter] or, since 1.1.4, [time, counter, start number, switched-on ms].
  static Snapshot _reading(List<Object?> e) {
    int? at(int i) => e.length > i && e[i] is num && (e[i] as num) >= 0 ? (e[i] as num).toInt() : null;
    return Snapshot(at(0) ?? 0, at(1) ?? -1, at(2), at(3));
  }

  @override
  Future<Snapshot?> currentReading(int nowMs) async {
    final c = await currentCounter();
    if (c == null) return null;
    final p = await _call<List<Object?>>('phoneRun', null, <Object?>[]);
    return _reading([nowMs, c, ...p]);
  }

  @override
  Future<void> clearSnapshots(int upToMs) =>
      _call<bool>('clearSnapshots', {'upToMs': upToMs});
  @override
  Future<int?> currentCounter() async {
    try {
      final r = await _m.invokeMethod<num>('currentCounter');
      return r?.toInt();
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  @override
  Future<void> openAppSettings() => _call<bool>('openAppSettings');
  @override
  Future<bool> batteryUnrestricted() => _call<bool>('batteryUnrestricted', null, false);
  @override
  Future<void> requestBatteryUnrestricted() => _call<bool>('requestBatteryUnrestricted');
  @override
  Future<void> shareFile(String name, String text) =>
      _call<bool>('shareFile', {'name': name, 'text': text});

  @override
  Stream<AccelSample> accelerometer() => _accel.receiveBroadcastStream().map((e) {
        final l = (e as List).cast<num>();
        return AccelSample(l[0].toDouble(), l[1].toDouble(), l[2].toDouble(), l[3].toDouble());
      }).handleError((Object e) {
        throw e is PlatformException ? TrackerError(e.code, e.message ?? 'Sensor error') : e;
      });

  @override
  Stream<GpsPoint> gps() => _gps.receiveBroadcastStream().map((e) {
        final l = (e as List).cast<num>();
        return GpsPoint(l[0].toDouble(), l[1].toDouble(), l[2].toDouble(), l[3].toInt());
      }).handleError((Object e) {
        throw e is PlatformException ? TrackerError(e.code, e.message ?? 'GPS error') : e;
      });

  @override
  Future<Map<String, bool>> senseSettings() async {
    final r = await _call<Map<Object?, Object?>>('getSense', null, <Object?, Object?>{});
    return {for (final e in r.entries) e.key.toString(): e.value == true};
  }

  @override
  Future<void> setSense(String name, bool on) =>
      _call<bool>('setSense', {'name': name, 'on': on});

  @override
  Future<List<String>> readSignals() async {
    final raw = await _call<List<Object?>>('readSignals', null, <Object?>[]);
    return [for (final e in raw) if (e is String) e];
  }

  @override
  Future<void> clearSignals(int upToMs) => _call<bool>('clearSignals', {'upToMs': upToMs});

  @override
  Future<void> eraseSensing() => _call<bool>('eraseSensing');

  @override
  Future<UsageRaw> readUsage() async {
    final r = await _call<Map<Object?, Object?>>('readUsage', null, <Object?, Object?>{});
    Map<String, T> typed<T>(Object? o, T Function(Object?) f) =>
        o is Map ? {for (final e in o.entries) e.key.toString(): f(e.value)} : <String, T>{};
    final usage = r['usage'];
    return UsageRaw(
      msByDay: usage is Map
          ? {
              for (final e in usage.entries)
                e.key.toString(): typed<int>(e.value, (v) => v is num ? v.toInt() : 0),
            }
          : {},
      powerMa: typed<double>(r['power'], (v) => v is num ? v.toDouble() : -1),
      present: typed<bool>(r['present'], (v) => v == true),
    );
  }
}

/// In-memory stand-in used by tests.
class FakeTracker implements Tracker {
  bool stepSensor = true;
  bool accelerometerPresent = true;
  bool tracking = false;
  Map<String, Perm> perms = {
    'activity': Perm.denied,
    'notifications': Perm.denied,
    'location': Perm.denied,
  };
  Perm nextRequestResult = Perm.granted;
  List<Snapshot> snaps = [];
  int? counter = 1000;
  bool battery = false;
  String? shared;
  bool failStart = false;
  final accelCtl = StreamController<AccelSample>.broadcast();
  final gpsCtl = StreamController<GpsPoint>.broadcast();
  int openSettingsCalls = 0;
  Map<String, bool> sense = {'sleep': true, 'screen': true, 'motion': false, 'light': false, 'gps': true};
  List<String> signals = [];
  UsageRaw usage = const UsageRaw();

  @override
  Future<bool> hasStepSensor() async => stepSensor;
  @override
  Future<bool> hasAccelerometer() async => accelerometerPresent;
  @override
  Future<bool> isTracking() async => tracking;
  @override
  Future<void> startTracking() async {
    if (failStart) throw TrackerError('start_failed', 'Could not start.');
    tracking = true;
  }

  @override
  Future<void> stopTracking() async => tracking = false;
  @override
  Future<Perm> permission(String name) async => perms[name] ?? Perm.granted;
  @override
  Future<Perm> requestPermission(String name) async {
    perms[name] = nextRequestResult;
    return nextRequestResult;
  }

  @override
  Future<List<Snapshot>> readSnapshots() async => [...snaps];
  @override
  Future<void> clearSnapshots(int upToMs) async =>
      snaps = snaps.where((s) => s.tMs > upToMs).toList();
  @override
  Future<int?> currentCounter() async => counter;
  @override
  Future<Snapshot?> currentReading(int nowMs) async {
    final c = await currentCounter();
    return c == null ? null : Snapshot(nowMs, c);
  }
  @override
  Future<void> openAppSettings() async => openSettingsCalls++;
  @override
  Future<bool> batteryUnrestricted() async => battery;
  @override
  Future<void> requestBatteryUnrestricted() async => battery = true;
  @override
  Future<void> shareFile(String name, String text) async => shared = '$name\n$text';
  @override
  Stream<AccelSample> accelerometer() => accelCtl.stream;
  @override
  Stream<GpsPoint> gps() => gpsCtl.stream;

  @override
  Future<Map<String, bool>> senseSettings() async => {...sense};
  @override
  Future<void> setSense(String name, bool on) async => sense[name] = on;
  @override
  Future<List<String>> readSignals() async => [...signals];
  @override
  Future<void> clearSignals(int upToMs) async => signals = signals.where((l) {
        final t = int.tryParse(l.split(',').first);
        return t != null && t > upToMs;
      }).toList();
  @override
  Future<UsageRaw> readUsage() async => usage;
  @override
  Future<void> eraseSensing() async {
    snaps = [];
    sense = {'sleep': true, 'screen': true, 'motion': false, 'light': false, 'gps': true};
    signals = [];
    usage = const UsageRaw();
  }
}
