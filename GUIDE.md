# NadavaRa: Setup and Use Guide

NadavaRa (Telugu for "walk") is a free step tracker and health coach for Android. Everything stays on your phone. There is no account, no cloud, no ads, and the app has no internet permission at all.

---

## Part 1. Install it on your phone (5 minutes)

1. Copy `NadavaRa-universal.apk` to your phone (52 MB, works on every phone). `NadavaRa-arm64.apk` is the same app in a smaller file (18 MB) for most newer phones (USB cable, WhatsApp to yourself, Google Drive, or email).
2. On the phone, open the file from Files or Downloads.
3. Android will say "For your security, your phone isn't allowed to install unknown apps from this source." Tap **Settings**, switch on **Allow from this source**, then go back.
4. Tap **Install**. If Play Protect says "Unknown developer" or "App not scanned", tap **More details**, then **Install anyway**. This message appears for every app that does not come from the Play Store. The app is signed with your own key, and you can check that the app has no internet permission (see Part 7).
5. Tap **Open**.

**Updating from an older version:** install the new file over the old one, do not uninstall first. Android replaces the app and keeps your data. From 1.1.2 you can switch freely between the small and the universal file. (Up to 1.1.1, installing universal over the small one was refused. That was a numbering mistake in the files, now fixed.)

Requirements: Android 9 or newer, and a phone with a hardware step counter (most phones made after 2015 have one). If your phone has none, the app tells you so and still gives you GPS workouts and the coach.

## Part 2. First run

1. **Welcome**: three promises (data stays on the phone, you control counting, works offline). Tap **Get started**.
2. **About you**: first name, sex, date of birth, height, weight, goal (lose / maintain / gain), food choice (veg / egg / non-veg), and optional health notes. These numbers are used only on your phone to fit your distance, calories and food plan to your body. The health notes matter: if you tick pregnancy, a long-term condition or an eating-disorder history, the coach will not give you a calorie target and will ask you to see a doctor or dietitian.
3. **Daily step goal**: the app suggests 8,000. Research shows most of the benefit is already there at about 7,000 steps, so lower or higher is your choice.
4. **Turn on step counting**: Android shows a short pop-up asking to allow physical activity and notifications. Tap **Allow**. You can also tap **Not now** and turn it on later from the Today screen.

## Part 3. Using the app

### Today
- **The switch at the top** turns step counting on or off. You never need to open Android Settings. Off means the phone is not counting and uses no extra battery. Steps taken while it is off are never added later.
- **The ring** shows steps against your goal, with distance (km), calories (kcal) and active minutes under it.
- **The tip about background apps**: some phones (Xiaomi, Oppo, Vivo, Samsung and others) stop apps in the background. Tap the tip and allow NadavaRa to keep running.
- **Last 7 days** bar chart with your goal line. Tap a bar to see that day.
- **Accuracy**: shows how closely your phone's count matched your own count when you last checked (see below).

### Trends
7 days, 30 days or a year of steps as a bar chart, with average, best day, total, days you reached the goal, and plain-language notes such as "Friday is your most active day".

### Workout
Pick Walk, Run, Hike or Cycle and tap **Start**. Recording continues with the screen off (a notification "NadavaRa is recording your workout" shows while it runs), so you can lock the phone and put it in your pocket. Stop it from the app when you finish. NadavaRa records time, distance, pace, calories and your route using GPS. It works without internet and the route is drawn on the phone. Ignore GPS readings that are poor or jump unrealistically (the app does this for you). Every workout is saved in History; tap one to see the route and delete it.

### Sleep
Two ways to log a night:
- **Suggested:** if the app can guess when you slept, a card appears here: "Looks like you slept 11:00 pm to 6:30 am". Tap **Save this**, **Change** or **Not right**. Nothing is saved until you tap.
- **By hand:** tap **Log last night** and pick the times.

How the guess works: it looks for 3 to 12 quiet hours with the screen off and no steps, starting after 6 pm and ending before about 2 pm. Motion and light sensors can help if you switch them on. Step counting and the Screen on/off switch must both be on all night. It is an estimate: it cannot tell sleep from lying still without touching your phone, and it cannot see sleep stages.

You get a 7-night chart and a **readiness score** (60% sleep, 40% yesterday's activity).

### Coach
- **Your daily plan**: calories, protein and water for your body, with your BMI. It uses the Mifflin-St Jeor equation, activity from your average steps, Asian BMI cut-offs (23 and 25), and a calorie floor of 1,200 (women) or 1,500 (men). Targets are never given if a safety rule applies (under 18, pregnancy or breastfeeding, a long-term condition, an eating-disorder history, or underweight with a weight-loss goal).
- **Ask**: tap a question, or type your own in the box at the bottom. The screen moves to your answer by itself. You can also ask about foods, for example "protein in paneer" or "calories in roti". Answers come only from the built-in library and your own numbers. If the library has no answer, the coach says so instead of guessing.
- **Learn**: 23 short articles, including step-by-step strength exercises, warm-up, stretches, a balanced plate and sleep tips, and a table of 64 foods, each listing its sources.
- Food values are **approximate typical values per 100 g**. Packaged food labels are more exact.
- The coach gives general information. It is not a doctor.

### Settings
- Step counting switch, accuracy check, keep-running permission.
- **Sensors and battery**: what each sensor is for, a switch for each one, a chart of the last 7 days, and a ranking of which sensor uses the most. **Battery alert**: pick a daily limit (0.25%, 0.5%, 1% or Off). When the sensors pass it, a warning appears on the Today screen when you open the app, naming the sensor that used the most.
- **Safety and how it works**: the safety note and common questions.
- Daily goal (the app suggests a goal after 7 days of data).
- Edit your profile.
- Look: Auto, Light or Dark.
- Your data: **export to CSV** (share it anywhere) and **delete all my data**.

## Part 4. Check your accuracy (one time, 1 minute)

Settings, then **Check accuracy**. Measure out a known distance (20 m by default, adjustable from 10 to 100 m) with a tape or by pacing it on a straight path. Hold the phone the way you normally carry it, tap **Start walking**, walk the distance at your normal pace, and tap stop. The app counts your steps with its own motion detector, compares that with the phone's hardware step counter, works out your stride length for distance, and shows a confidence level (High if the two agree within 10%, Medium within 25%). Do it once in normal shoes. Repeat if you change how you carry the phone.

## Part 5. Phone test checklist (please do these and tell me anything that fails)

I tested the logic, screens and build on a computer. Real walking and background behaviour can only be proven on a real phone, so please try these:

| # | Test | Expected |
|---|------|----------|
| 1 | Install, open, finish onboarding | Today screen shows the ring at 0 |
| 2 | Switch counting on and allow the pop-ups | A notification "Counting steps" appears |
| 3 | Walk 100 steps, count them, open the app | Steps within about 10% of your count |
| 4 | Lock the screen, put the phone in a pocket, walk 5 minutes | Steps keep rising when you open the app |
| 5 | Swipe the app away from recent apps, walk 100 steps | Counting continues |
| 6 | Switch counting off, walk 100 steps, switch on | Those 100 steps are **not** added |
| 7 | Restart the phone, wait 2 minutes, open the app | Counting resumes; no extra or lost steps |
| 8 | Wait past midnight (or check next morning) | Steps are split between the two days |
| 9 | Deny permission, then try again | A clear message, never a crash |
| 10 | Record a 5-minute GPS walk outside with the screen locked | A recording notification shows; distance and route look right with no gaps |
| 11 | Switch to Dark in Settings | All screens readable |
| 12 | Settings, then Export CSV | File opens in a share sheet |
| 13 | Airplane mode on | Everything still works |
| 14 | Leave step counting on overnight with the phone beside you. Next morning use the phone for 2 minutes, then open Sleep | A card suggests times close to your real ones. Nothing is saved until you tap |
| 15 | Switch Motion on for one night, off the next | Suggestions still work both nights |
| 16 | Settings, then Sensors and battery, after a day | Each sensor shows hours and an estimate; the ranking chart is filled in |
| 17 | Switch GPS off, record a 2-minute workout | No location pop-up; time and steps are saved, no route |
| 18 | Coach: type a question on the phone keyboard | The answer is on screen at once, no scrolling |
| 19 | Install this version over the old one without uninstalling, then switch: install the other file (small or universal) over it | Both install. Your old steps and workouts are still there, and counting continues |
| 20 | Sensors and battery: set the alert to 0.25%, record a 30-minute GPS workout, reopen the app | A battery warning shows on Today and names GPS |
| 21 | Battery check after a day | Look at Android battery usage; NadavaRa should be low |
| 22 | Step accuracy: note the number on Today. Lock the phone, put it in your trouser pocket, walk and count 200 steps yourself. Open the app and wait 10 seconds | The number rises by about 200 (180 to 220 is normal for a phone) |
| 23 | Keep Today open in your hand and walk 30 steps | The number moves by itself within about 15 seconds |
| 24 | Longest one: a walk of 20 minutes or more with the phone locked the whole time | Every minute of the walk is counted. Before 1.1.3 such walks could be mostly lost |
| 25 | After updating to 1.1.4 with a wrong day saved (such as 155,832) | Today shows a "Wrong step count" card. Tap **Correct it**, type your best guess or 0. The day, the chart and the averages change |
| 26 | Restart the phone, walk 50 steps, open the app | About 50 steps are added, never thousands |

If a test fails, note the phone model, Android version and what happened.

**If steps still look wrong:** open Settings, Check accuracy, **Share step report** and send that file. It shows every step reading and what the app did with it. It holds only step numbers and times.

## Part 6. If counting stops in the background

Some phone makers kill background apps. Fix once:
1. In NadavaRa, tap the background tip and allow "unrestricted"/"don't optimise".
2. Settings, Apps, NadavaRa, Battery, set to **Unrestricted** (Xiaomi: "No restrictions", plus Autostart on).
3. Lock the app in recents (long-press the app card, tap the lock).
See dontkillmyapp.com for your brand.

## Part 7. Privacy, in plain words

- All data lives in a database on your phone. Nothing is sent anywhere.
- The app has **no internet permission**. You can confirm this: Settings, Apps, NadavaRa, Permissions shows only Physical activity, Notifications and Location (Location is used only while a workout is recording).
- Android cloud backup and phone-to-phone transfer are switched off for this app, so your data does not leave even through those.
- **The catch**: uninstalling the app deletes your data. On many phones Android first asks whether to keep the app data: tick it if you plan to reinstall. Export a CSV first if you want to keep it.

## Part 8. What it does not do (v1)

Honest limits, so there are no surprises:
- No Health Connect or Google Fit sync.
- No hourly heat-map and no "you have been sitting" alerts.
- No timed pause (counting is on or off).
- No friends, challenges or social features.
- No map background: your route is drawn as a line, offline.
- Sleep times are suggested or entered by hand. No sleep stages, no snoring, no afternoon naps.
- Battery use per sensor is an estimate. Android does not tell apps the exact figure.
- The coach is rule-based, not an AI chat. It answers only what is in its library.
- Step counts from any phone can differ by a few percent; the accuracy check tells you yours.

## Part 9. Build it yourself on a laptop (optional)

You do not need this to use the app; it is for rebuilding or changing it.

1. Install Flutter 3.50 (flutter.dev) and Android Studio (for the Android SDK, platform 36).
2. Open a terminal in the project folder (`fit`).
3. `flutter pub get`
4. `flutter analyze lib test` (expect "No issues found")
5. `flutter test` (expect all tests passed). For the Android service: `cd android`, then `gradlew :app:testDebugUnitTest` (22 tests)
6. `flutter build apk --release`. The APK is in `build/app/outputs/flutter-apk/app-release.apk`.

Signing: the file `android/key.properties` and the key file `android/app/nadavara-release.jks` sign your app. If maven.org is slow or blocked, add a Maven mirror in `~/.gradle/init.d`.

### The signing key (very important)
- **Back up `nadavara-release.jks` and `key.properties` to two safe places** (two pen drives, for example).
- **Never share them or put them on the internet.** Anyone who has them can publish fake updates that Android will accept as yours.
- **If you lose them**, you can still build, but phones with the old app must uninstall it (losing their data) before installing a new version.

## Part 10. Share the app for free

You can host the download page at no cost:
1. Create a free GitHub account and a **new public repository** (for example `nadavara-app`). Keep the source code in a separate private repo if you want it private.
2. Create a **Release** and attach `NadavaRa-arm64.apk` and `NadavaRa-universal.apk`. GitHub hosts files up to 2 GB free.
3. Turn on **GitHub Pages** for the repo and add a one-page `index.html` with a Download button linking to the release file.
4. Tell people: download, tap, allow "Install unknown apps" for that source.

Android developer verification: Google is rolling out a rule that apps installed outside the Play Store must come from a verified developer (starting in a few countries on 30 Sep 2026, worldwide in 2027). A free limited account for small groups (up to 20 devices) exists, and a full account costs a one-time US$25. Installing with a USB cable (ADB) is exempt. For you and your own friends, this changes little today; check Google's page before sharing widely.

## Part 11. Sources used by the coach

- Ding et al., Lancet Public Health 2025: about 7,000 steps a day, benefit grows from 2,000 to 5,000-7,000.
- Paluch et al. 2022: risk falls up to 6,000-8,000 steps (age 60+) and 8,000-10,000 (younger adults).
- ICMR-NIN Dietary Guidelines for Indians 2024: added salt at most 5 g/day, limit high-fat, sugar and salt foods, avoid protein powders.
- WHO 2020 physical activity guidelines: 150-300 minutes a week.
- WHO: free sugars below 10% of energy.
- AASM/SRS: 7 or more hours of sleep for adults.
- WHO 2004 Lancet expert consultation: BMI cut-offs for Asians.
- Mifflin et al. 1990: resting energy equation.
- Compendium of Physical Activities: MET values for walking, running, hiking and cycling.
- NHS (UK): strength exercises, warm-up and stretches.
- WHO healthy diet fact sheet; ICMR-NIN My Plate for the Day.
- CDC: tips for good sleep.
- Food values: approximate typical values per 100 g.
