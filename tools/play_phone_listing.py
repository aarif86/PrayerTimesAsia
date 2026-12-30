"""Puts the phone pictures (design/store/play/en/phone-1..8.png) on the English Google Play page.
Changes only the store page pictures, never the app. Malay and Indonesian pictures stay as they are.
Uses the same service account as the Play release (PLAY_SERVICE_ACCOUNT_JSON). Google reviews the change."""
import glob, json, os, re, sys
import google.auth.transport.requests
from google.oauth2 import service_account
import requests

APP = "applications/com.prayertimesasia.app"
BASE = "https://androidpublisher.googleapis.com/androidpublisher/v3/" + APP
UPLOAD = "https://androidpublisher.googleapis.com/upload/androidpublisher/v3/" + APP
LANG = "en-US"

files = sorted(glob.glob("design/store/play/en/phone-*.png"), key=lambda p: int(re.search(r"-(\d+)\.png$", p).group(1)))
if not 2 <= len(files) <= 8:
    sys.exit(f"Google wants 2 to 8 phone pictures, found {len(files)}. Nothing sent.")

creds = service_account.Credentials.from_service_account_info(
    json.loads(os.environ["PLAY_SERVICE_ACCOUNT_JSON"]), scopes=["https://www.googleapis.com/auth/androidpublisher"])
creds.refresh(google.auth.transport.requests.Request())
H = {"Authorization": "Bearer " + creds.token}


def call(method, url, **kw):
    r = requests.request(method, url, headers={**H, **kw.pop("extra", {})}, timeout=300, **kw)
    if r.status_code >= 300:
        sys.exit(f"Google said {r.status_code}: {r.text[:600]}\nNothing was changed on the store page.")
    return r.json() if r.text else {}


edit = call("POST", BASE + "/edits", json={})["id"]
spot = f"/edits/{edit}/listings/{LANG}/phoneScreenshots"
print("Pictures there now:", len(call("GET", BASE + spot).get("images", [])))
call("DELETE", BASE + spot)
for f in files:
    with open(f, "rb") as fh:
        call("POST", UPLOAD + spot, data=fh.read(), extra={"Content-Type": "image/png"})
    print("uploaded", os.path.basename(f))
got = len(call("GET", BASE + spot).get("images", []))
if got != len(files):
    sys.exit(f"Google has {got} pictures, expected {len(files)}. Not saved.")
commit = f"{BASE}/edits/{edit}:commit"
r = requests.post(commit, headers=H, timeout=300)
if r.status_code == 400 and "changesNotSentForReview" in r.text:
    # Google wants a person to press the last button for this app right now.
    call("POST", commit, params={"changesNotSentForReview": "true"})
    print("Saved in Play Console, NOT sent yet. Open Publishing overview and press Send changes for review.")
elif r.status_code >= 300:
    sys.exit(f"Google said {r.status_code}: {r.text[:600]}\nNothing was changed on the store page.")
else:
    print("Sent. The new pictures show on Google Play once Google has checked them.")
