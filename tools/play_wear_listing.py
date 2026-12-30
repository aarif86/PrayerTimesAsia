"""Uploads the Wear OS screenshots (design/store/wear/<language>/*.png) to the Google Play listing.
Uses the same service account as the Play release workflow (PLAY_SERVICE_ACCOUNT_JSON in the
environment). Replaces the Wear OS screenshots of each language folder. Prints what Play answers.
Does not publish the app: it only changes the store listing, which Play reviews."""
import glob, json, os, sys
import google.auth.transport.requests
from google.oauth2 import service_account
import requests

PACKAGE = "com.prayertimesasia.app"
BASE = "https://androidpublisher.googleapis.com/androidpublisher/v3/applications/" + PACKAGE
UPLOAD = "https://androidpublisher.googleapis.com/upload/androidpublisher/v3/applications/" + PACKAGE
LANG_CODES = {"en": "en-US", "ms": "ms", "id": "id"}

creds = service_account.Credentials.from_service_account_info(
    json.loads(os.environ["PLAY_SERVICE_ACCOUNT_JSON"]),
    scopes=["https://www.googleapis.com/auth/androidpublisher"])
creds.refresh(google.auth.transport.requests.Request())
H = {"Authorization": "Bearer " + creds.token}

def call(method, url, **kw):
    r = requests.request(method, url, headers=H, timeout=120, **kw)
    print(method, url.split("/applications/")[1][:70], r.status_code)
    if r.status_code >= 300:
        print(r.text[:600]); sys.exit(1)
    return r.json() if r.text else {}

edit = call("POST", BASE + "/edits", json={})["id"]
for folder in sorted(glob.glob("design/store/wear/*/")):
    lang = LANG_CODES.get(os.path.basename(folder.rstrip("/")))
    if not lang: continue
    call("DELETE", f"{BASE}/edits/{edit}/listings/{lang}/wearScreenshots")
    for f in sorted(glob.glob(folder + "*.png")):
        with open(f, "rb") as fh:
            r = requests.post(f"{UPLOAD}/edits/{edit}/listings/{lang}/wearScreenshots",
                              headers={**H, "Content-Type": "image/png"}, data=fh, timeout=300)
        print("upload", os.path.basename(f), r.status_code, r.text[:200])
        if r.status_code >= 300: sys.exit(1)
# After Play has rejected an update it will not take changes straight into review: it asks for
# them to be saved first, and the owner then presses "Send changes for review" in Play Console.
r = requests.post(f"{BASE}/edits/{edit}:commit", headers=H, timeout=120)
print("commit", r.status_code)
if r.status_code < 300:
    print("Committed. The store listing change now goes through Play's review.")
elif "changesNotSentForReview" in r.text:
    call("POST", f"{BASE}/edits/{edit}:commit?changesNotSentForReview=true")
    print("Saved, not yet sent. Press Send changes for review in Play Console, Publishing overview.")
else:
    print(r.text[:600]); sys.exit(1)
