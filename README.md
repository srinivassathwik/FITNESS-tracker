# NadavaRa

Free, offline step tracker with a built-in health and diet coach for Android.
All data stays on the phone: no account, no cloud, no internet permission.

- **Use it / install it / test it on your phone:** see [GUIDE.md](GUIDE.md)
- **Build it:** `flutter pub get`, `flutter test`, `flutter build apk --release`
- **Before every release:** raise the number after `+` in `pubspec.yaml`, build, then run `python3 tool/check_release.py <small.apk> <universal.apk>`. It must say OK, or updates will be refused on phones.
- **Website, FAQ and safety text:** edit `tool/site_content.py`, then `python3 tool/gen_site.py --arm <arm64.apk> --uni <universal.apk>`; output is in `site/`
- **Logo:** `assets/brand/`; regenerate icons with `python tool/make_icons.py`
- **Screenshots of every screen:** `flutter test tool/shots_test.dart` (needs the Roboto fonts path edited at the top of that file)
