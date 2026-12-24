/// On-phone storage (SQLite). Nothing here ever leaves the device.
library;

import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../domain/profile.dart';
import '../domain/step_log.dart';

class WorkoutRecord {
  const WorkoutRecord({
    this.id,
    required this.startMs,
    required this.endMs,
    required this.type,
    required this.distanceM,
    required this.steps,
    required this.kcal,
    required this.route,
  });
  final int? id;
  final int startMs;
  final int endMs;
  final String type; // walk, run, cycle, hike
  final double distanceM;
  final int steps;
  final double kcal;

  /// List of [lat, lon] pairs.
  final List<List<double>> route;

  int get durationS => ((endMs - startMs) / 1000).round();
}

class SleepRecord {
  const SleepRecord(this.date, this.bedMs, this.wakeMs);
  final String date; // date of waking
  final int bedMs;
  final int wakeMs;
  double get hours => (wakeMs - bedMs) / 3600000.0;
}

class AppDb {
  AppDb._(this._db);
  final Database _db;

  static const _version = 1;

  /// Opens (and creates, if needed) the database at [path].
  static Future<AppDb> open(String path, {DatabaseFactory? factory}) async {
    final f = factory ?? databaseFactory;
    final db = await f.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: _version,
        onCreate: (db, v) async {
          await db.execute('CREATE TABLE days(date TEXT PRIMARY KEY, steps INTEGER NOT NULL, active_sec INTEGER NOT NULL DEFAULT 0)');
          await db.execute('CREATE TABLE workouts(id INTEGER PRIMARY KEY AUTOINCREMENT, start_ms INTEGER NOT NULL, end_ms INTEGER NOT NULL, type TEXT NOT NULL, distance_m REAL NOT NULL, steps INTEGER NOT NULL, kcal REAL NOT NULL, route TEXT NOT NULL)');
          await db.execute('CREATE TABLE sleep(date TEXT PRIMARY KEY, bed_ms INTEGER NOT NULL, wake_ms INTEGER NOT NULL)');
          await db.execute('CREATE TABLE weights(date TEXT PRIMARY KEY, kg REAL NOT NULL)');
          await db.execute('CREATE TABLE kv(k TEXT PRIMARY KEY, v TEXT NOT NULL)');
        },
      ),
    );
    return AppDb._(db);
  }

  Future<void> close() => _db.close();

  // ---- key/value -------------------------------------------------------
  Future<String?> getKv(String k) async {
    final r = await _db.query('kv', where: 'k = ?', whereArgs: [k]);
    return r.isEmpty ? null : r.first['v'] as String;
  }

  Future<void> setKv(String k, String v) => _db.insert(
      'kv', {'k': k, 'v': v},
      conflictAlgorithm: ConflictAlgorithm.replace);

  // ---- profile ---------------------------------------------------------
  Future<UserProfile?> loadProfile() async {
    final s = await getKv('profile');
    if (s == null) return null;
    try {
      return UserProfile.fromJson((jsonDecode(s) as Map).cast<String, Object?>());
    } catch (_) {
      return null; // damaged record: treat as "not set up" instead of crashing
    }
  }

  Future<void> saveProfile(UserProfile p) => setKv('profile', jsonEncode(p.toJson()));

  // ---- settings (int/bool/string through kv) --------------------------
  Future<int> getInt(String k, int fallback) async =>
      int.tryParse(await getKv(k) ?? '') ?? fallback;
  Future<void> setInt(String k, int v) => setKv(k, '$v');

  // ---- steps -----------------------------------------------------------
  /// Adds results of [processSnapshots] and remembers the last snapshot, all
  /// in one transaction so a crash can never double count.
  Future<void> applyStepResult(StepLogResult r) async {
    await _db.transaction((txn) async {
      final save = txn.batch(); // everything in one go
      for (final e in r.steps.entries) {
        save.rawInsert(
            'INSERT INTO days(date, steps, active_sec) VALUES(?, ?, 0) '
            'ON CONFLICT(date) DO UPDATE SET steps = steps + excluded.steps',
            [e.key, e.value]);
      }
      for (final e in r.activeSeconds.entries) {
        save.rawInsert(
            'INSERT INTO days(date, steps, active_sec) VALUES(?, 0, ?) '
            'ON CONFLICT(date) DO UPDATE SET active_sec = active_sec + excluded.active_sec',
            [e.key, e.value]);
      }
      void put(String k, String? v) => v == null
          ? save.delete('kv', where: 'k = ?', whereArgs: [k])
          : save.insert('kv', {'k': k, 'v': v}, conflictAlgorithm: ConflictAlgorithm.replace);
      final last = r.last, low = r.low, before = r.before;
      if (last != null) {
        put('last_snap', _snapText(last));
        put('step_allowance', '${r.allowance}');
      }
      put('step_low', low == null ? null : _snapText(low));
      put('step_before', before == null ? null : _snapText(before));
      put('step_added', before == null ? null : '${r.addedSince}');
      if (r.trace.isNotEmpty) {
        final old = await txn.query('kv', where: 'k = ?', whereArgs: ['step_trace']);
        final lines = [if (old.isNotEmpty) ...(old.first['v'] as String).split('\n'), ...r.trace];
        put('step_trace', (lines.length > maxTrace ? lines.sublist(lines.length - maxTrace) : lines).join('\n'));
      }
      await save.commit(noResult: true);
    });
  }

  /// See [StepLogResult.allowance].
  Future<int> stepAllowance() => getInt('step_allowance', 0);

  /// How many readings the step report keeps.
  static const maxTrace = 400;

  static String _snapText(Snapshot s) => s.boot == null && s.upMs == null
      ? '${s.tMs},${s.counter}'
      : '${s.tMs},${s.counter},${s.boot ?? ''},${s.upMs ?? ''}';

  Future<Snapshot?> _snap(String key) async {
    final p = (await getKv(key))?.split(',');
    if (p == null || p.length < 2) return null;
    final t = int.tryParse(p[0]), c = int.tryParse(p[1]);
    if (t == null || c == null) return null;
    return Snapshot(t, c, p.length > 2 ? int.tryParse(p[2]) : null, p.length > 3 ? int.tryParse(p[3]) : null);
  }

  Future<Snapshot?> lastSnapshot() => _snap('last_snap');

  /// See [StepLogResult.low].
  Future<Snapshot?> lowSnapshot() => _snap('step_low');

  /// See [StepLogResult.before].
  Future<Snapshot?> beforeSnapshot() => _snap('step_before');
  Future<int> stepsAddedSince() => getInt('step_added', 0);

  /// The last readings and what was done with each, newest last.
  Future<String> stepTrace() async => await getKv('step_trace') ?? '';

  /// Replaces the total of one day, after the person corrected it.
  Future<void> setDaySteps(String date, int steps) =>
      _db.update('days', {'steps': steps}, where: 'date = ?', whereArgs: [date]);

  /// Forget the last snapshot so the next one starts a new baseline. Used when
  /// tracking is switched off, so steps taken while off are not counted later.
  Future<void> clearLastSnapshot() =>
      _db.delete('kv', where: 'k IN (?, ?, ?, ?, ?)',
          whereArgs: ['last_snap', 'step_low', 'step_before', 'step_added', 'step_allowance']);

  /// Steps per day for dates from [fromKey] to [toKey] inclusive.
  Future<Map<String, int>> stepsBetween(String fromKey, String toKey) async {
    final r = await _db.query('days',
        where: 'date >= ? AND date <= ?', whereArgs: [fromKey, toKey]);
    return {for (final row in r) row['date'] as String: row['steps'] as int};
  }

  Future<Map<String, int>> activeSecBetween(String fromKey, String toKey) async {
    final r = await _db.query('days',
        where: 'date >= ? AND date <= ?', whereArgs: [fromKey, toKey]);
    return {for (final row in r) row['date'] as String: row['active_sec'] as int};
  }

  Future<int> totalDaysWithData() async {
    final r = await _db.rawQuery('SELECT COUNT(*) c FROM days WHERE steps > 0');
    return (r.first['c'] as int?) ?? 0;
  }

  // ---- workouts --------------------------------------------------------
  Future<int> addWorkout(WorkoutRecord w) => _db.insert('workouts', {
        'start_ms': w.startMs,
        'end_ms': w.endMs,
        'type': w.type,
        'distance_m': w.distanceM,
        'steps': w.steps,
        'kcal': w.kcal,
        'route': jsonEncode(w.route),
      });

  Future<List<WorkoutRecord>> workouts({int limit = 50}) async {
    final r = await _db.query('workouts', orderBy: 'start_ms DESC', limit: limit);
    return r.map((m) {
      final raw = jsonDecode(m['route'] as String) as List;
      return WorkoutRecord(
        id: m['id'] as int,
        startMs: m['start_ms'] as int,
        endMs: m['end_ms'] as int,
        type: m['type'] as String,
        distanceM: (m['distance_m'] as num).toDouble(),
        steps: m['steps'] as int,
        kcal: (m['kcal'] as num).toDouble(),
        route: raw.map((e) => (e as List).map((n) => (n as num).toDouble()).toList()).toList(),
      );
    }).toList();
  }

  Future<void> deleteWorkout(int id) =>
      _db.delete('workouts', where: 'id = ?', whereArgs: [id]);

  // ---- sleep -----------------------------------------------------------
  Future<void> saveSleep(SleepRecord s) => _db.insert(
      'sleep', {'date': s.date, 'bed_ms': s.bedMs, 'wake_ms': s.wakeMs},
      conflictAlgorithm: ConflictAlgorithm.replace);

  Future<List<SleepRecord>> sleepBetween(String fromKey, String toKey) async {
    final r = await _db.query('sleep',
        where: 'date >= ? AND date <= ?', whereArgs: [fromKey, toKey], orderBy: 'date');
    return r
        .map((m) => SleepRecord(m['date'] as String, m['bed_ms'] as int, m['wake_ms'] as int))
        .toList();
  }

  Future<void> deleteSleep(String date) =>
      _db.delete('sleep', where: 'date = ?', whereArgs: [date]);

  // ---- weight ----------------------------------------------------------
  Future<void> saveWeight(String date, double kg) => _db.insert(
      'weights', {'date': date, 'kg': kg},
      conflictAlgorithm: ConflictAlgorithm.replace);

  Future<List<MapEntry<String, double>>> weights() async {
    final r = await _db.query('weights', orderBy: 'date');
    return r.map((m) => MapEntry(m['date'] as String, (m['kg'] as num).toDouble())).toList();
  }

  // ---- export / erase --------------------------------------------------
  /// Everything as a CSV text (days, then workouts, sleep, weights).
  Future<String> exportCsv() async {
    final b = StringBuffer();
    b.writeln('# NadavaRa export. All data comes from this phone.');
    b.writeln('section,date,steps,active_minutes');
    for (final row in await _db.query('days', orderBy: 'date')) {
      b.writeln('day,${row['date']},${row['steps']},${((row['active_sec'] as int) / 60).round()}');
    }
    b.writeln('section,start,end,type,distance_m,steps,kcal');
    for (final w in await workouts(limit: 100000)) {
      b.writeln('workout,${DateTime.fromMillisecondsSinceEpoch(w.startMs).toIso8601String()},'
          '${DateTime.fromMillisecondsSinceEpoch(w.endMs).toIso8601String()},${w.type},'
          '${w.distanceM.toStringAsFixed(1)},${w.steps},${w.kcal.toStringAsFixed(1)}');
    }
    b.writeln('section,date,bed,wake,hours');
    for (final s in await sleepBetween('0000-00-00', '9999-99-99')) {
      b.writeln('sleep,${s.date},${DateTime.fromMillisecondsSinceEpoch(s.bedMs).toIso8601String()},'
          '${DateTime.fromMillisecondsSinceEpoch(s.wakeMs).toIso8601String()},${s.hours.toStringAsFixed(2)}');
    }
    b.writeln('section,date,kg');
    for (final w in await weights()) {
      b.writeln('weight,${w.key},${w.value}');
    }
    return b.toString();
  }

  /// Deletes everything, including the profile.
  Future<void> eraseAll() async {
    await _db.transaction((txn) async {
      for (final t in ['days', 'workouts', 'sleep', 'weights', 'kv']) {
        await txn.delete(t);
      }
    });
  }
}
