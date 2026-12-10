"""Store control from a phone: look at, pause or resume a rollout on both stores.

Run only through the "Store control" workflow (GitHub mobile > Actions > Run workflow).
Modes:
  status        read only, prints Apple phased release and Google production rollout
  apple-pause   pauses the Apple phased release of the newest version that has one
  apple-resume  resumes it
  play-halt     halts the Google Play production staged rollout
  play-resume   resumes the halted rollout at the same share it had
  play-raise-50  raises the live (in progress) rollout to 50%, only if it is lower now
  play-raise-100 releases the live (in progress) rollout to everyone
Nothing here can submit a build or lower a share.
Secrets come from the environment, never printed.
"""
import base64
import json
import os
import sys
import time
import urllib.error
import urllib.request

MODE = os.environ.get('MODE', 'status')
BUNDLE = 'com.prayertimesasia.app'
MODES = {'status', 'apple-pause', 'apple-resume', 'play-halt', 'play-resume', 'play-raise-50', 'play-raise-100'}
if MODE not in MODES:
    sys.exit(f'Unknown mode {MODE!r}. Use one of: {", ".join(sorted(MODES))}')


# ---------- Apple ----------
def apple_token():
    import jwt  # PyJWT
    key = base64.b64decode(os.environ['APPLE_API_KEY_BASE64']).decode()
    return jwt.encode(
        {'iss': os.environ['APPLE_API_ISSUER_ID'], 'iat': int(time.time()),
         'exp': int(time.time()) + 900, 'aud': 'appstoreconnect-v1'},
        key, algorithm='ES256', headers={'kid': os.environ['APPLE_API_KEY_ID'], 'typ': 'JWT'})


def apple(method, path, body=None):
    req = urllib.request.Request(
        'https://api.appstoreconnect.apple.com' + path, method=method,
        data=json.dumps(body).encode() if body else None,
        headers={'Authorization': f'Bearer {APPLE_TOKEN}', 'Content-Type': 'application/json'})
    try:
        with urllib.request.urlopen(req, timeout=30) as r:
            raw = r.read()
            return json.loads(raw) if raw else {}
    except urllib.error.HTTPError as e:
        sys.exit(f'Apple said {e.code}: {e.read().decode()[:400]}')


def apple_phased():
    """Returns (version string, phased release id, state) for the newest version that has one."""
    apps = apple('GET', f'/v1/apps?filter[bundleId]={BUNDLE}')['data']
    if not apps:
        sys.exit('No Apple app with that bundle id')
    versions = apple('GET', f"/v1/apps/{apps[0]['id']}/appStoreVersions?limit=5")['data']
    for v in versions:
        try:
            p = apple('GET', f"/v1/appStoreVersions/{v['id']}/appStoreVersionPhasedRelease")['data']
        except SystemExit:
            continue
        if p:
            a = p['attributes']
            return v['attributes']['versionString'], p['id'], a['phasedReleaseState'], a.get('currentDayNumber')
    return None


def apple_part():
    found = apple_phased()
    if not found:
        print('Apple: no phased release found on the newest versions.')
        return
    ver, pid, state, day = found
    print(f'Apple: version {ver}, phased release is {state}, day {day} of 7.')
    want = {'apple-pause': 'PAUSED', 'apple-resume': 'ACTIVE'}.get(MODE)
    if not want:
        return
    if state == 'COMPLETE':
        sys.exit('Apple: the phased release is already complete, nothing to pause.')
    if state == want:
        print(f'Apple: already {want}, nothing to do.')
        return
    # Only pause from ACTIVE and only resume from PAUSED. Never start an INACTIVE one.
    if state != ('ACTIVE' if want == 'PAUSED' else 'PAUSED'):
        sys.exit(f'Apple: it is {state}, so {MODE} does not apply. Nothing changed.')
    apple('PATCH', f'/v1/appStoreVersionPhasedReleases/{pid}',
          {'data': {'type': 'appStoreVersionPhasedReleases', 'id': pid,
                    'attributes': {'phasedReleaseState': want}}})
    print(f'Apple: changed to {want}.')


# ---------- Google Play ----------
def play_token():
    import google.auth.transport.requests
    from google.oauth2 import service_account
    info = json.loads(os.environ['PLAY_SERVICE_ACCOUNT_JSON'])
    creds = service_account.Credentials.from_service_account_info(
        info, scopes=['https://www.googleapis.com/auth/androidpublisher'])
    creds.refresh(google.auth.transport.requests.Request())
    return creds.token


def play(method, path, body=None):
    req = urllib.request.Request(
        'https://androidpublisher.googleapis.com/androidpublisher/v3/applications/'
        f'{BUNDLE}{path}', method=method,
        data=json.dumps(body).encode() if body is not None else None,
        headers={'Authorization': f'Bearer {PLAY_TOKEN}', 'Content-Type': 'application/json'})
    try:
        with urllib.request.urlopen(req, timeout=30) as r:
            raw = r.read()
            return json.loads(raw) if raw else {}
    except urllib.error.HTTPError as e:
        sys.exit(f'Google said {e.code}: {e.read().decode()[:400]}')


def play_part():
    edit = play('POST', '/edits', {})['id']
    try:
        track = play('GET', f'/edits/{edit}/tracks/production')
        releases = track.get('releases', [])
        live = [r for r in releases if r.get('status') in ('inProgress', 'halted')]
        for r in releases:
            print(f"Google: release {r.get('name')} codes {r.get('versionCodes')} is {r.get('status')}"
                  + (f" at {float(r['userFraction']) * 100:g}%" if r.get('userFraction') else ''))
        if MODE.startswith('play-raise'):
            target = 0.5 if MODE == 'play-raise-50' else 1.0
            prog = [r for r in releases if r.get('status') == 'inProgress']
            if len(prog) != 1:
                sys.exit(f'Google: expected exactly one release in progress, found {len(prog)}. Nothing changed.')
            r = prog[0]
            now = float(r.get('userFraction') or 0)
            if now >= target:
                print(f'Google: already at {now * 100:g}%, nothing to do.')
                return
            if target >= 1.0:
                r['status'] = 'completed'
                r.pop('userFraction', None)
                # Completing a release replaces the older completed one, so send only this one
                # plus anything halted or draft. Two completed releases can be refused.
                releases = [r] + [x for x in releases if x is not r and x.get('status') in ('halted', 'draft')]
            else:
                r['userFraction'] = target
            play('PUT', f'/edits/{edit}/tracks/production', {'track': 'production', 'releases': releases})
            play('POST', f'/edits/{edit}:commit')
            print(f'Google: raised to {target * 100:g}%.')
            edit = None
            return
        if MODE not in ('play-halt', 'play-resume'):
            return
        want_from, want_to = ('inProgress', 'halted') if MODE == 'play-halt' else ('halted', 'inProgress')
        target = [r for r in live if r.get('status') == want_from]
        if not target:
            print(f'Google: no release is {want_from}, nothing to do.')
            return
        for r in releases:
            if r in target:
                r['status'] = want_to
        play('PUT', f'/edits/{edit}/tracks/production', {'track': 'production', 'releases': releases})
        play('POST', f'/edits/{edit}:commit')
        print(f'Google: changed to {want_to}.')
        edit = None
    finally:
        if edit:
            try:
                play('DELETE', f'/edits/{edit}')
            except SystemExit:
                pass


if MODE == 'status' or MODE.startswith('apple'):
    APPLE_TOKEN = apple_token()
    if MODE == 'status':
        try:
            apple_part()
        except SystemExit as e:   # show Google even if Apple fails
            print(f'Apple: {e}')
    else:
        apple_part()
if MODE == 'status' or MODE.startswith('play'):
    PLAY_TOKEN = play_token()
    play_part()
