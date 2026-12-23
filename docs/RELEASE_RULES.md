# Rules for every future NadavaRa update

1. **Updates must install over the old app.** Same app id (`app.nadavara.nadavara`), same signing key, and a higher number after `+` in `pubspec.yaml`. The small and universal files share one number.
2. **Old data must survive.** Never delete or rename a stored table, column or setting. If the database must change, raise its version, add an `onUpgrade` step, and add a test that opens a file made by the older version.
3. **Do not change what already works.** Add new things beside the old ones. If an existing feature really has to change, ask the owner first and say exactly what will be different.
4. **Never edit a file in `test_released/`** to make it pass. Those tests lock the behaviour people already have. If one fails, fix the app. A locked test changes only after the owner agreed to that change (rule 3).
5. **Release only with `tool/release.sh`.** If it stops, nothing is published.
6. **Privacy stays.** No internet permission, no cloud backup, no account.
7. After each release, copy the new feature tests into `test_released/`, refresh `SHA256SUMS`, and set `HIGHEST_RELEASED`.

Baseline: version 1.1.2 (number 5000). It passes all 199 original version 1.0 tests, unedited. `locked_basics_test.dart` covers six basics the older tests missed; it passes on the 1.0 code too.
