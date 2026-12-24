"""Single source of truth for the FAQ, safety note and sensor guide.

Run `python3 tool/gen_site.py` to regenerate:
  - lib/knowledge/faq.dart        (shown inside the app)
  - site/*                        (the public download page, with SEO data)
Every statement here must stay true to the app. tests check the permission claims.
"""

NAME = 'NadavaRa'
VERSION = '1.1.4'
TAGLINE = 'Free offline step counter with a built-in health coach for Android'
SHORT = ('NadavaRa is a free Android step counter, activity tracker and offline diet and fitness coach. '
         'It has no internet permission, no account and no ads, so your data stays on your phone.')

SAFETY = [
    ('No internet access', 'The app does not have the internet permission, so Android itself stops it from sending anything out.'),
    ('No account, no ads, no trackers', 'You never sign in, and nothing about you is collected or sold.'),
    ('Data stays on your phone', 'Steps, workouts, sleep and weight are saved only on this phone. Android cloud backup is turned off for the app.'),
    ('You are in control', 'Every sensor has its own switch. You can export a copy or delete everything from Settings at any time.'),
    ('You confirm your sleep', 'Sleep times the app guesses are only suggestions until you tap Save. The screen and sensor notes behind a guess stay on the phone and are cleared after about four days.'),
    ('Not a medical device', 'It gives general fitness and nutrition information. It does not diagnose or treat anything.'),
]

# name, job, switch-off effect, default
SENSORS = [
    ('Step counter', 'Counts your steps and walking time.', 'Steps are not counted and sleep times are not suggested.', 'On'),
    ('Screen on/off', 'Notes when the screen turned on or off, to guess when you went to bed and woke up.', 'Sleep times are not suggested.', 'On'),
    ('Motion (accelerometer)', 'Checks whether the phone was lying still, to help guess your sleep. It does not count your daily steps.', 'Sleep guesses lose this hint. Nothing else changes.', 'Off'),
    ('Light', 'Notes whether the room was dark. Only a hint, never decisive.', 'Sleep guesses lose the dark-room note.', 'Off'),
    ('GPS', 'Draws your route and distance while you record a workout.', 'Workouts save time and steps, without a route.', 'On, but only runs during workouts'),
]

PERMISSIONS = [
    ('Physical activity', 'To read the phone\'s step counter.'),
    ('Notifications', 'To show the small "counting steps" notice that keeps counting alive.'),
    ('Location (while recording a workout)', 'To draw your route and distance. Not used otherwise.'),
    ('Run in the foreground (health and location types)', 'So counting and workouts continue when the screen is off.'),
    ('Start when the phone restarts', 'So counting resumes after a reboot.'),
    ('Ignore battery optimisation', 'Asked only if you allow it, so Android does not stop counting.'),
]

FAQ = [
    ('What is NadavaRa?',
     'NadavaRa is a free Android app that counts your steps, records walks and workouts, tracks sleep and weight, and includes an offline coach for diet and fitness. It works without internet.'),
    ('Is NadavaRa free?',
     'Yes. It is free with no ads, no account and no subscription. Nothing is locked behind a payment.'),
    ('Is NadavaRa safe?',
     'It was built to be private by design. The app has no internet permission, so it cannot send your data anywhere. It has no account, ads or trackers, cloud backup is turned off, and every optional sensor can be switched off. Its install file is signed, and you can check its SHA-256 fingerprint on the download page.'),
    ('Does NadavaRa upload or share my data?',
     'No. It has no internet permission, so Android does not allow it to connect to any network. Your steps, workouts, sleep and weight stay in the app on your phone. The only way data leaves is if you choose Export and share the file yourself.'),
    ('What permissions does NadavaRa need and why?',
     'Physical activity (to read the step counter), notifications (for the small counting notice), location (only while you record a workout), running in the foreground (so counting continues with the screen off), starting after a restart, and an optional battery-optimisation exemption. It does not ask for contacts, camera, microphone, photos or the internet.'),
    ('How does NadavaRa count steps?',
     'It uses the step-counter chip built into your phone, which counts using very little power. The app reads that count every few minutes, and every few seconds while the Today screen is open, turns it into daily totals, and estimates distance from your height or measured stride. Calories are estimated from your weight and active minutes.'),
    ('How accurate is the step count?',
     'About as accurate as your phone\'s own step sensor. No phone counts perfectly: where you carry it, how you walk and the phone model all matter. Most phones wait for about ten steps in a row before they count, so the number can move in small jumps. For the best count keep the phone in a pocket and allow the app to run in the background. Steps are not counted while the phone is lying on a table. The accuracy check in Settings lets you walk a short distance and tune your stride length.'),
    ('Why did NadavaRa once show a huge number of steps, like 150,000?',
     'The step chip in a phone holds every step since the phone was switched on. Up to version 1.1.3 a brief hiccup in that number could be mistaken for a phone restart, and all of those steps were added at once. Version 1.1.4 checks for a real restart and ignores hiccups. If a wrong day is already saved, the Today screen offers to correct it.'),
    ('Does NadavaRa drain the battery?',
     'It is designed to use very little. It relies on the phone\'s low-power step chip and saves readings in batches. Optional sensors (motion and light) are off by default, and the Sensors and battery screen shows an estimate of what each one uses so you can switch off any you do not need. A warning appears on the Today screen when they pass a daily limit you choose.'),
    ('How does sleep detection work?',
     'Phones cannot truly measure sleep, so NadavaRa makes an estimate. It looks for a long quiet stretch of at least three hours with the screen off and almost no steps (a quick look at the phone or a bathroom trip is allowed), with optional help from the motion and light sensors. It then suggests a bedtime and wake time. It goes into your sleep history only when you tap Save, and you can change or dismiss the suggestion. It cannot tell sleep stages.'),
    ('Which sensor does what?',
     'The step counter counts steps. Screen on/off, motion and light only help guess your sleep. GPS only draws your route during a workout. You can switch each one on or off in Settings, then Sensors and battery.'),
    ('Why does the motion sensor not count my steps?',
     'Steps come from the dedicated step counter, which is more accurate and uses less power. The motion sensor is used to see whether the phone was still during the night, and for a moment when you run the accuracy check yourself.'),
    ('What if I sleep late or in a bright room?',
     'The light sensor is only a hint and never decides on its own, so a late morning sleep or a bright room is fine. The app looks for sleep of three to twelve hours that starts after 6 pm and ends before about 2 pm. Afternoon naps and later sleep are not detected, so add those yourself. Step counting must be on for the whole period.'),
    ('Does NadavaRa work offline?',
     'Yes, completely. Everything, including the coach, runs on the phone with no connection.'),
    ('Is the coach an AI chatbot?',
     'No. The coach is a set of rules and a built-in library of foods and short articles, with named sources such as WHO, ICMR-NIN and published studies. It cannot make things up. When it does not know, it says so. Food values are approximate.'),
    ('Is NadavaRa a medical device?',
     'No. It gives general fitness and nutrition information and does not replace a doctor or dietitian. Stop exercising and get medical help if you have chest pain, severe breathlessness or fainting.'),
    ('Which Android versions are supported?',
     'Android 9 or newer. The main download works on every one of these phones. The smaller download is for 64-bit phones, which is most phones sold in recent years.'),
    ('How do I update NadavaRa without losing my data?',
     'Download the new version and install it over the old one. Do not uninstall first. Android replaces the app and keeps your steps, workouts, sleep and settings. You can switch between the main and the smaller download at any time.'),
    ('What if Android says "App not installed" when I update?',
     'Check that you opened the newest file, because an older download in your Downloads folder cannot replace a newer app. Also check that the phone has free space. Versions 1.1.1 and older could refuse the update when switching from the smaller to the universal download. Version 1.1.2 fixed this. Before you uninstall anything, export your data from Settings.'),
    ('Why does Android warn me when I install it?',
     'Android shows a warning for any app installed outside the Play Store. Choose More details, then Install anyway. To be sure the file is genuine, compare its SHA-256 fingerprint with the one shown on the download page.'),
    ('How do I delete my data?',
     'Open Settings and choose Delete all my data, or uninstall the app (if Android offers to keep the app data, leave that box empty). Because nothing is stored in the cloud, deleting it on your phone removes it everywhere.'),
    ('Can I move my data to a new phone?',
     'Cloud backup is off on purpose, so data does not move by itself. Use Settings, then Export my data (CSV), to save a copy before you switch phones.'),
    ('Is NadavaRa on the Google Play Store?',
     'Not yet. For now it is a direct download from the NadavaRa website.'),
]
