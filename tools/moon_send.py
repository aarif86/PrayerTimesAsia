#!/usr/bin/env python3
"""Send the iPhone broadcast for what tools/moon_watch.py confirmed.

    python3 tools/moon_send.py out.json            # dry run unless the secrets are set
Needs (repository secrets, set by the owner): APNS_KEY_ID, APNS_TEAM_ID, APNS_KEY_P8
(an APNs auth key with push, NOT the App Store Connect key) and the channel ids in
config/moon-watch.json. Without them it only prints what it would send.
Apple needs HTTP/2, so: pip install "httpx[http2]" pyjwt cryptography
Apple docs: sending-broadcast-push-notification-requests-to-apns
"""
import json
import os
import pathlib
import sys
import time

ROOT = pathlib.Path(__file__).resolve().parent.parent
BUNDLE = 'com.prayertimesasia.app'  # the iPhone app's bundle id (see ios/project.yml)
HOST = {'production': 'https://api-broadcast.push.apple.com:443', 'development': 'https://api-broadcast.sandbox.push.apple.com:443'}
NAMES = {'MUIS': 'MUIS', 'JAKIM': 'JAKIM', 'KEMENAG': 'Kemenag', 'KHEU': 'Brunei Ministry of Religious Affairs'}


def payload(item):
    event = 'ramadan' if item['event'] == '1_ramadan' else 'raya'
    return {'aps': {
        'timestamp': int(time.time()),
        'event': 'update',
        'content-state': {'phase': 'announced', 'event': event, 'authority': item['authority'], 'date': item['date']},
        # words come from the app in the person's own language (Localizable.strings keys moon.alert.*)
        'alert': {'title': {'loc-key': f'moon.alert.{event}.title'},
                  'body': {'loc-key': f'moon.alert.{event}.body', 'loc-args': [NAMES.get(item['authority'], item['authority'])]},
                  'sound': 'default'}}}


def main():
    out = json.loads(pathlib.Path(sys.argv[1]).read_text())
    channels = json.loads((ROOT / 'config' / 'moon-watch.json').read_text())['channels']
    key = os.environ.get('APNS_KEY_P8')
    live = bool(key and os.environ.get('APNS_KEY_ID') and os.environ.get('APNS_TEAM_ID'))
    env = os.environ.get('APNS_ENV', 'production')
    failed = False
    for item in out.get('sent', []):
        chan = channels.get(item['authority'], '')
        body = payload(item)
        if not (live and chan):
            print(f'DRY RUN, would send to {item["authority"]} channel "{chan or "(none yet)"}": {json.dumps(body)}')
            continue
        import httpx
        import jwt
        token = jwt.encode({'iss': os.environ['APNS_TEAM_ID'], 'iat': int(time.time())}, key, algorithm='ES256',
                           headers={'kid': os.environ['APNS_KEY_ID']})
        headers = {'authorization': f'bearer {token}', 'apns-channel-id': chan, 'apns-push-type': 'liveactivity',
                   'apns-expiration': str(int(time.time()) + 6 * 3600)  # stored up to 6 hours (channel keeps the most recent message), 'apns-priority': '10'}
        with httpx.Client(http2=True, timeout=30) as c:
            r = c.post(f'{HOST[env]}/4/broadcasts/apps/{BUNDLE}', headers=headers, json=body)
        print(item['authority'], r.status_code, r.text[:200])
        failed |= r.status_code != 200
    return 1 if failed else 0


if __name__ == '__main__':
    sys.exit(main())
