"""Prints the errors of the newest failed Xcode Cloud build for a branch (CI only, read only)."""
import base64, json, os, sys, time, urllib.error, urllib.request
import jwt

BASE = 'https://api.appstoreconnect.apple.com'
key = base64.b64decode(os.environ['APPLE_API_KEY_BASE64']).decode()
token = jwt.encode({'iss': os.environ['APPLE_API_ISSUER_ID'], 'iat': int(time.time()), 'exp': int(time.time()) + 900,
                    'aud': 'appstoreconnect-v1'}, key, algorithm='ES256',
                   headers={'kid': os.environ['APPLE_API_KEY_ID'], 'typ': 'JWT'})

def call(path):
    url = path if path.startswith('http') else BASE + path
    req = urllib.request.Request(url, headers={'Authorization': f'Bearer {token}'})
    try:
        with urllib.request.urlopen(req, timeout=60) as r:
            return json.loads(r.read())
    except urllib.error.HTTPError as e:
        print(f'Apple said {e.code} for {url}: {e.read().decode()[:400]}')
        return {'data': []}

app = call('/v1/apps?filter[bundleId]=com.prayertimesasia.app')['data'][0]['id']
product = call(f'/v1/ciProducts?filter[app]={app}')['data'][0]['id']
runs = call(f'/v1/ciProducts/{product}/buildRuns?limit=5&sort=-number')['data']
for run in runs[:3]:
    a = run['attributes']
    print('RUN', a.get('number'), a.get('completionStatus'), a.get('sourceCommit', {}).get('commitSha', '')[:7])
    if a.get('completionStatus') not in ('FAILED', 'ERRORED'):
        continue
    for act in call(f"/v1/ciBuildRuns/{run['id']}/actions")['data']:
        aa = act['attributes']
        print(' ACTION', aa.get('name'), aa.get('completionStatus'))
        if aa.get('completionStatus') in ('FAILED', 'ERRORED'):
            for iss in call(f"/v1/ciBuildActions/{act['id']}/issues?limit=50")['data']:
                ia = iss['attributes']
                print('  ISSUE', ia.get('issueType'), (ia.get('fileSource') or {}).get('path'), (ia.get('fileSource') or {}).get('lineNumber'), ia.get('message'))
    break
