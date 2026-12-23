#!/usr/bin/env bash
# The only way to make a NadavaRa release. Stops at the first problem.
#   tool/release.sh               all checks, then build both files and check they can update old apps
#   tool/release.sh --tests-only  only prove that nothing old has changed
set -euo pipefail
cd "$(dirname "$0")/.."
step() { echo; echo "== $1"; }

if [ "${1:-}" != "--tests-only" ]; then
  step "Version number is higher than the last release"
  new=$(sed -n 's/^version: .*+\([0-9]*\)$/\1/p' pubspec.yaml)
  last=$(sed -n 's/^HIGHEST_RELEASED = \([0-9]*\).*/\1/p' tool/check_release.py)
  [ "$new" -gt "$last" ] || { echo "STOP: raise the number after + in pubspec.yaml above $last (now $new)"; exit 1; }
  echo "$new > $last"
fi

step "Locked tests of released features have not been edited"
(cd test_released && sha256sum --quiet -c SHA256SUMS) || { echo "STOP: a locked test was changed"; exit 1; }
[ "$(ls test_released/*.dart | wc -l)" = "$(wc -l < test_released/SHA256SUMS)" ] || { echo "STOP: a locked test was added or removed"; exit 1; }

step "Everything that worked before still works"
flutter test test_released

step "Code check and all current tests"
flutter analyze lib test tool
flutter test

step "Android service tests"
[ -f android/gradlew ] || flutter build apk --config-only >/dev/null  # a fresh copy has no gradlew yet
(cd android && ./gradlew -q :app:testDebugUnitTest)
[ "${1:-}" = "--tests-only" ] && { echo; echo "OK: nothing old has changed"; exit 0; }

step "Build both files"
flutter build apk --release
flutter build apk --release --split-per-abi
O=build/app/outputs/flutter-apk
step "Both files install over every older version"
python3 tool/check_release.py $O/app-arm64-v8a-release.apk $O/app-release.apk
python3 tool/gen_site.py --arm $O/app-arm64-v8a-release.apk --uni $O/app-release.apk
echo; echo "OK to publish. Then set HIGHEST_RELEASED = $new in tool/check_release.py"
