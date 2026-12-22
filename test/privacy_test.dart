import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final manifest = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();

  test('the shipped app has no internet permission', () {
    expect(manifest.contains('android.permission.INTERNET'), isFalse);
    expect(manifest.contains('ACCESS_NETWORK_STATE'), isFalse);
  });

  test('cloud backup and device transfer are switched off', () {
    expect(manifest, contains('android:allowBackup="false"'));
    expect(manifest, contains('android:dataExtractionRules="@xml/data_extraction_rules"'));
    final rules = File('android/app/src/main/res/xml/data_extraction_rules.xml').readAsStringSync();
    final cloud = rules.substring(rules.indexOf('<cloud-backup>'), rules.indexOf('</cloud-backup>'));
    final transfer = rules.substring(rules.indexOf('<device-transfer>'), rules.indexOf('</device-transfer>'));
    for (final part in [cloud, transfer]) {
      for (final d in ['root', 'file', 'database', 'sharedpref', 'external']) {
        expect(part.contains('<exclude domain="$d"'), isTrue, reason: 'missing $d');
      }
    }
  });

  test('only the permissions the app needs are requested', () {
    final used = RegExp(r'uses-permission android:name="android\.permission\.([A-Z_]+)"')
        .allMatches(manifest)
        .map((m) => m.group(1)!)
        .toSet();
    expect(used, {
      'ACTIVITY_RECOGNITION', 'POST_NOTIFICATIONS', 'FOREGROUND_SERVICE', 'FOREGROUND_SERVICE_HEALTH',
      'FOREGROUND_SERVICE_LOCATION',
      'ACCESS_FINE_LOCATION', 'ACCESS_COARSE_LOCATION', 'RECEIVE_BOOT_COMPLETED',
      'REQUEST_IGNORE_BATTERY_OPTIMIZATIONS',
    });
  });

  test('no network code or analytics in the app source', () {
    final bad = RegExp(r'HttpClient|package:http|dio|Socket\.connect|firebase|analytics|WebSocket|Uri\.https|https?://');
    final hits = <String>[];
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.dart')) continue;
      for (final line in f.readAsLinesSync()) {
        if (line.trimLeft().startsWith('//')) continue;
        if (bad.hasMatch(line)) hits.add('${f.path}: $line');
      }
    }
    expect(hits, isEmpty, reason: hits.join('\n'));
  });

  test('pubspec has no network or tracking packages', () {
    final y = File('pubspec.yaml').readAsStringSync();
    for (final name in ['http:', 'dio:', 'firebase', 'google_mobile_ads', 'sentry', 'analytics']) {
      expect(y.contains(name), isFalse, reason: name);
    }
  });

  test('app name and id', () {
    expect(manifest, contains('android:label="NadavaRa"'));
    final g = File('android/app/build.gradle.kts').readAsStringSync();
    expect(g, contains('applicationId = "app.nadavara.nadavara"'));
    expect(g, contains('minSdk = 28'));
  });
}
