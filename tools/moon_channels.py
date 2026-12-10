#!/usr/bin/env python3
"""One-time: create the Apple broadcast channels (one per authority) and print their ids.

    APNS_KEY_ID=... APNS_TEAM_ID=... APNS_KEY_P8="$(cat AuthKey.p8)" python3 tools/moon_channels.py MUIS JAKIM KEMENAG KHEU

Only after the owner has switched on Broadcast for com.prayertimesasia.app in the Apple developer
portal (Identifiers > the app > Push Notifications > Broadcast). Paste the printed ids into
config/moon-watch.json "channels". Storage policy 1 = Apple keeps the most recent message, so a phone
that was off at announcement time still shows the card when it comes back.
Apple docs: sending-channel-management-requests-to-apns
"""
import os
import sys
import time

BUNDLE = 'com.prayertimesasia.app'


def main():
    import httpx
    import jwt
    token = jwt.encode({'iss': os.environ['APNS_TEAM_ID'], 'iat': int(time.time())}, os.environ['APNS_KEY_P8'],
                       algorithm='ES256', headers={'kid': os.environ['APNS_KEY_ID']})
    # Production management port is 2196 (sandbox is 2195), per Apple docs.
    host = 'https://api-manage-broadcast.push.apple.com:2196'
    with httpx.Client(http2=True, timeout=30) as c:
        for name in sys.argv[1:]:
            r = c.post(f'{host}/1/apps/{BUNDLE}/channels', headers={'authorization': f'bearer {token}'},
                       json={'message-storage-policy': 1, 'push-type': 'LiveActivity'})
            print(name, r.status_code, r.headers.get('apns-channel-id', r.text[:200]))


if __name__ == '__main__':
    main()
