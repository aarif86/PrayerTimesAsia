"""Starts one Xcode Cloud build through the App Store Connect API (CI only, started by hand).

Env: APPLE_API_KEY_ID, APPLE_API_ISSUER_ID, APPLE_API_KEY_BASE64 (same secrets as asc_status.py),
BUNDLE_ID, WORKFLOW (workflow name, default TestFlight), BRANCH.
Prints the build number so it can be followed in App Store Connect, Xcode Cloud, Builds.
"""
import base64
import json
import os
import sys
import time
import urllib.error
import urllib.request

import jwt  # PyJWT

BASE = 'https://api.appstoreconnect.apple.com'
key = base64.b64decode(os.environ['APPLE_API_KEY_BASE64']).decode()
token = jwt.encode(
    {'iss': os.environ['APPLE_API_ISSUER_ID'], 'iat': int(time.time()), 'exp': int(time.time()) + 900,
     'aud': 'appstoreconnect-v1'},
    key, algorithm='ES256', headers={'kid': os.environ['APPLE_API_KEY_ID'], 'typ': 'JWT'})


def call(path, body=None):
    url = path if path.startswith('http') else BASE + path
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(url, data=data, headers={'Authorization': f'Bearer {token}', 'Content-Type': 'application/json'})
    try:
        with urllib.request.urlopen(req, timeout=60) as r:
            return json.loads(r.read())
    except urllib.error.HTTPError as e:
        sys.exit(f'Apple said {e.code} for {url}: {e.read().decode()[:600]}')


bundle = os.environ['BUNDLE_ID']
workflow_name = os.environ.get('WORKFLOW', 'TestFlight')
branch = os.environ['BRANCH']
status_only = os.environ.get('ACTION') == 'status'

app = (call(f'/v1/apps?filter[bundleId]={bundle}')['data'] or [None])[0]
if not app:
    sys.exit(f'No app with bundle id {bundle} in App Store Connect')
products = call(f"/v1/ciProducts?filter[app]={app['id']}")['data']
if not products:
    sys.exit('This app has no Xcode Cloud product yet')
product = products[0]['id']

if status_only:
    runs = call(f'/v1/ciProducts/{product}/buildRuns?limit=8&sort=-number')['data']
    for r in runs:
        a = r['attributes']
        print(f"Build {a.get('number')}: {a.get('executionProgress')} {a.get('completionStatus')} started {a.get('startedDate')} finished {a.get('finishedDate')}")
    sys.exit(0)

workflows = call(f'/v1/ciProducts/{product}/workflows?limit=50')['data']
wf = [w for w in workflows if w['attributes']['name'] == workflow_name]
if not wf:
    sys.exit('No workflow named %r. Found: %s' % (workflow_name, ', '.join(w['attributes']['name'] for w in workflows)))
if not wf[0]['attributes'].get('isEnabled', True):
    sys.exit(f'Workflow {workflow_name!r} is switched off in App Store Connect')

repos = call(f'/v1/ciProducts/{product}/primaryRepositories')['data']
if not repos:
    sys.exit('The Xcode Cloud product has no repository')
ref = None
url = f"/v1/scmRepositories/{repos[0]['id']}/gitReferences?limit=200"
while url and not ref:
    page = call(url)
    for r in page['data']:
        if r['attributes']['kind'] == 'BRANCH' and r['attributes']['name'] == branch:
            ref = r
            break
    url = page.get('links', {}).get('next')
if not ref:
    sys.exit(f'Xcode Cloud does not know a branch called {branch!r}. Push it first.')

run = call('/v1/ciBuildRuns', {'data': {
    'type': 'ciBuildRuns',
    'attributes': {'clean': False},
    'relationships': {
        'workflow': {'data': {'type': 'ciWorkflows', 'id': wf[0]['id']}},
        'sourceBranchOrTag': {'data': {'type': 'scmGitReferences', 'id': ref['id']}},
    }}})['data']
print(f"Started Xcode Cloud build {run['attributes'].get('number')} of workflow {workflow_name!r} on branch {branch!r}.")
print('Follow it in App Store Connect, your app, Xcode Cloud, Builds. Apple emails when it ends.')
