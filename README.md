# NadavaRa

Free, offline step tracker with a built-in health and diet coach for Android.
All data stays on the phone: no account, no cloud, no internet permission.

- **Use it / install it / test it on your phone:** see [GUIDE.md](GUIDE.md)
- **Build it:** `flutter pub get`, `flutter test`, `flutter build apk --release`
- **Every release:** follow `docs/RELEASE_RULES.md` and run `tool/release.sh`. It stops if an old feature changed or if phones would refuse the update.
- **Website, FAQ and safety text:** edit `tool/site_content.py`, then `python3 tool/gen_site.py --arm <arm64.apk> --uni <universal.apk>`; output is in `site/`
- **Logo:** `assets/brand/`; regenerate icons with `python tool/make_icons.py`
- **Screenshots of every screen:** `flutter test tool/shots_test.dart` (needs the Roboto fonts path edited at the top of that file)
