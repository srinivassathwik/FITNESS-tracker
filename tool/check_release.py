#!/usr/bin/env python3
"""Refuses a release that would not install over an older NadavaRa.

  python3 tool/check_release.py small.apk universal.apk     (needs aapt2 and apksigner on PATH or in $BT)
Android only updates in place when the app id and signing key match and the version code is not lower.
After publishing, raise HIGHEST_RELEASED to the new version code.
"""
import os, re, subprocess, sys

HIGHEST_RELEASED = 5000  # 1.1.2. (1.1.1 was 2003 small, 3 universal: that mismatch blocked updates)
APP_ID = 'app.nadavara.nadavara'
KEY = 'e8f6d37af08db3154257e4595640f0c3'  # start of the public certificate fingerprint (not a secret)

bt = os.environ.get('BT', '')
def run(tool, *a): return subprocess.run([os.path.join(bt, tool), *a], capture_output=True, text=True).stdout
codes, bad = set(), []
if len(sys.argv) < 2: sys.exit('give the APK files to check')
for f in sys.argv[1:]:
    m = re.search(r"package: name='([^']+)' versionCode='(\d+)' versionName='([^']+)'", run('aapt2', 'dump', 'badging', f))
    if not m: sys.exit(f'cannot read {f}')
    code = int(m[2]); codes.add(code)
    if m[1] != APP_ID: bad.append(f'{f}: app id is {m[1]}')
    if code <= HIGHEST_RELEASED: bad.append(f'{f}: version code {code} is not above {HIGHEST_RELEASED}')
    if KEY not in run('apksigner', 'verify', '--print-certs', f): bad.append(f'{f}: signed with a different key')
    if 'permission.INTERNET' in run('aapt2', 'dump', 'permissions', f): bad.append(f'{f}: has the internet permission')
    print(f'{os.path.basename(f)}: {m[3]} code {code}')
if len(codes) > 1: bad.append(f'the files have different version codes {codes}: switching between them would fail')
print('\n'.join('BLOCKED ' + b for b in bad) or 'OK: installs over every earlier version')
sys.exit(1 if bad else 0)
