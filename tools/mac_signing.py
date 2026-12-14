"""Makes the Mac App Store signing pieces for one build, then (cleanup) removes them (CI only).

Uses the App Store Connect API key (needs Admin access). Writes into $OUT:
  app.p12, installer.p12 (password in P12_PASSWORD, written to $GITHUB_ENV)
  app.provisionprofile, widgets.provisionprofile
Modes: `python3 tools/mac_signing.py make` and `python3 tools/mac_signing.py cleanup`.
The ids of what was made are kept in $OUT/made.json so cleanup removes only those.
Nothing here touches the iPhone certificate or profiles.
"""
import base64
import json
import os
import secrets
import sys
import time
import urllib.error
import urllib.request

import jwt  # PyJWT
from cryptography import x509
from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import rsa
from cryptography.hazmat.primitives.serialization import pkcs12
from cryptography.x509.oid import NameOID

OUT = os.environ.get('OUT', 'build/macsign')
os.makedirs(OUT, exist_ok=True)
APP_ID = 'com.prayertimesasia.app'
WIDGET_ID = 'com.prayertimesasia.app.widgets'


def token():
    key = base64.b64decode(os.environ['APPLE_API_KEY_BASE64']).decode()
    return jwt.encode(
        {'iss': os.environ['APPLE_API_ISSUER_ID'], 'iat': int(time.time()), 'exp': int(time.time()) + 900,
         'aud': 'appstoreconnect-v1'},
        key, algorithm='ES256', headers={'kid': os.environ['APPLE_API_KEY_ID'], 'typ': 'JWT'})


def call(method, path, body=None):
    req = urllib.request.Request('https://api.appstoreconnect.apple.com' + path, method=method,
                                 data=json.dumps(body).encode() if body is not None else None,
                                 headers={'Authorization': f'Bearer {token()}', 'Content-Type': 'application/json'})
    try:
        with urllib.request.urlopen(req, timeout=60) as r:
            raw = r.read()
            return json.loads(raw) if raw else {}
    except urllib.error.HTTPError as e:
        print(f'{method} {path} -> {e.code}: {e.read().decode()[:800]}')
        raise


def make_cert(kind, password):
    key = rsa.generate_private_key(public_exponent=65537, key_size=2048)
    csr = x509.CertificateSigningRequestBuilder().subject_name(
        x509.Name([x509.NameAttribute(NameOID.COMMON_NAME, 'Prayer Times Asia Mac')])).sign(key, hashes.SHA256())
    csr_pem = csr.public_bytes(serialization.Encoding.PEM).decode()
    try:
        r = call('POST', '/v1/certificates', {'data': {'type': 'certificates', 'attributes': {
            'certificateType': kind, 'csrContent': csr_pem}}})
    except urllib.error.HTTPError:
        show_certs()
        raise
    cert_id = r['data']['id']
    der = base64.b64decode(r['data']['attributes']['certificateContent'])
    cert = x509.load_der_x509_certificate(der)
    p12 = pkcs12.serialize_key_and_certificates(
        b'pta-mac', key, cert, None, serialization.BestAvailableEncryption(password.encode()))
    return cert_id, p12


def show_certs():
    """Print the account's certificates (read only), so a refused request shows what is in the way."""
    try:
        for c in call('GET', '/v1/certificates?limit=200')['data']:
            a = c['attributes']
            print(f"  certificate {c['id']}: {a.get('certificateType')} {a.get('displayName') or a.get('name')} "
                  f"platform={a.get('platform')} expires={a.get('expirationDate')}")
    except Exception as e:
        print('  could not list certificates:', e)


def bundle_id(identifier):
    r = call('GET', f'/v1/bundleIds?filter[identifier]={identifier}&limit=20')
    for d in r['data']:
        if d['attributes']['identifier'] == identifier:
            return d['id']
    raise SystemExit(f'No bundle id {identifier} in the developer account')


def make_profile(name, ident, cert_id):
    r = call('POST', '/v1/profiles', {'data': {'type': 'profiles', 'attributes': {
        'name': name, 'profileType': 'MAC_CATALYST_APP_STORE'}, 'relationships': {
        'bundleId': {'data': {'type': 'bundleIds', 'id': bundle_id(ident)}},
        'certificates': {'data': [{'type': 'certificates', 'id': cert_id}]}}}})
    return r['data']['id'], base64.b64decode(r['data']['attributes']['profileContent'])


def make():
    if os.environ.get('REMOVE_LEFTOVER_CERT'):
        remove_leftover(os.environ['REMOVE_LEFTOVER_CERT'].strip())
    password = secrets.token_hex(12)
    stamp = time.strftime('%m%d%H%M')
    made = {'certs': [], 'profiles': []}
    json.dump(made, open(f'{OUT}/made.json', 'w'))

    def save():
        json.dump(made, open(f'{OUT}/made.json', 'w'))

    app_cert, p12 = make_cert('DISTRIBUTION', password)
    made['certs'].append(app_cert); save()
    open(f'{OUT}/app.p12', 'wb').write(p12)
    inst_cert, p12 = make_cert('MAC_INSTALLER_DISTRIBUTION', password)
    made['certs'].append(inst_cert); save()
    open(f'{OUT}/installer.p12', 'wb').write(p12)
    names = {}
    for ident, label, fname in [(APP_ID, 'PTA Mac App', 'app'), (WIDGET_ID, 'PTA Mac Widgets', 'widgets')]:
        name = f'{label} {stamp}'
        pid, content = make_profile(name, ident, app_cert)
        made['profiles'].append(pid); save()
        open(f'{OUT}/{fname}.provisionprofile', 'wb').write(content)
        names[fname] = name
    with open(os.environ['GITHUB_ENV'], 'a') as env:
        env.write(f'P12_PASSWORD={password}\nMAC_APP_PROFILE={names["app"]}\nMAC_WIDGETS_PROFILE={names["widgets"]}\n')
    print('Made 2 certificates and 2 profiles:', names)


def cleanup():
    path = f'{OUT}/made.json'
    if not os.path.exists(path):
        print('Nothing was made, nothing to remove.')
        return
    made = json.load(open(path))
    left = []
    for path in [f'/v1/profiles/{pid}' for pid in made['profiles']] + [f'/v1/certificates/{cid}' for cid in made['certs']]:
        for attempt in range(3):
            try:
                call('DELETE', path)
                break
            except urllib.error.HTTPError as e:
                if e.code == 404:
                    break  # already gone
            except Exception as e:  # a timeout here once left a certificate behind
                print(f'DELETE {path} try {attempt + 1}: {e}')
            time.sleep(5)
        else:
            left.append(path)
    if left:
        print('Could NOT remove:', ', '.join(left))
    else:
        print('Removed what this run made.')


def remove_leftover(cert_id):
    """Revoke one named Apple Distribution certificate a past run failed to remove (owner's say-so only)."""
    c = call('GET', f'/v1/certificates/{cert_id}')['data']['attributes']
    if c.get('certificateType') != 'DISTRIBUTION':
        raise SystemExit(f'{cert_id} is {c.get("certificateType")}, not an Apple Distribution certificate; left alone.')
    print(f'Revoking leftover {cert_id}: {c.get("name")} expires {c.get("expirationDate")}')
    call('DELETE', f'/v1/certificates/{cert_id}')


if __name__ == '__main__':
    make() if sys.argv[1] == 'make' else cleanup()
