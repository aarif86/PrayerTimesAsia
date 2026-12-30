"""Puts the Windows pictures (design/store/windows/en/windows-1..7.png) on the English Microsoft Store page.

  MODE=status  only look: what is live, what is waiting, how many pictures
  MODE=send    copy the live submission, swap its English screenshots, send it to Microsoft

The app itself is not touched. It stops if another submission is waiting or a rollout is not finalized.
Method: learn.microsoft.com/windows/uwp/monetize/manage-app-submissions
"""
import glob, io, json, os, re, sys, time, zipfile
import requests

APP = "9PJP1C2L5CWB"
API = f"https://manage.devcenter.microsoft.com/v1.0/my/applications/{APP}"
MODE = os.environ.get("MODE", "status")

r = requests.post(f"https://login.microsoftonline.com/{os.environ['AZURE_AD_TENANT_ID']}/oauth2/token", timeout=60, data={
    "grant_type": "client_credentials", "client_id": os.environ["AZURE_AD_APPLICATION_CLIENT_ID"],
    "client_secret": os.environ["AZURE_AD_APPLICATION_SECRET"], "resource": "https://manage.devcenter.microsoft.com"})
if r.status_code != 200:
    sys.exit(f"Microsoft sign in failed ({r.status_code}).")
H = {"Authorization": "Bearer " + r.json()["access_token"]}


def call(method, path, body=None):
    q = requests.request(method, API + path, headers=H, json=body, timeout=180)
    if q.status_code >= 300:
        raise RuntimeError(f"Microsoft said {q.status_code} to {method} {path.split('?')[0]}: {q.text[:500]}")
    return q.json() if q.text else {}


app = call("GET", "")
live, waiting = app.get("lastPublishedApplicationSubmission"), app.get("pendingApplicationSubmission")
if waiting:
    print("Waiting submission:", waiting["id"], call("GET", f"/submissions/{waiting['id']}/status").get("status"))
if live:
    s = call("GET", f"/submissions/{live['id']}")
    roll = s.get("packageDeliveryOptions", {}).get("packageRollout", {})
    print("Live submission:", live["id"], "rollout:", roll.get("isPackageRollout"), roll.get("packageRolloutStatus"))
    for lang, l in s["listings"].items():
        print(" ", lang, sum(i["imageType"] == "Screenshot" for i in l["baseListing"].get("images", [])), "screenshots")
if MODE != "send":
    sys.exit(0)
if waiting:
    sys.exit("Another submission is still waiting with Microsoft. Nothing sent. Try again once it is live.")
if roll.get("isPackageRollout") and roll.get("packageRolloutStatus") == "PackageRolloutInProgress":
    sys.exit("The last rollout is not finalized. Press Finalize in Partner Center first. Nothing sent.")

files = sorted(glob.glob("design/store/windows/en/windows-*.png"), key=lambda p: int(re.search(r"-(\d+)\.png$", p).group(1)))
if not 1 <= len(files) <= 10:
    sys.exit(f"Microsoft wants 1 to 10 screenshots, found {len(files)}. Nothing sent.")
sub = call("POST", "/submissions")
sid = sub["id"]
try:
    english = [k for k in sub["listings"] if k.lower().startswith("en")]
    if not english:
        raise RuntimeError("No English page found.")
    for lang in english:
        images = sub["listings"][lang]["baseListing"].setdefault("images", [])
        for i in images:
            if i["imageType"] == "Screenshot":
                i["fileStatus"] = "PendingDelete"
        images += [{"fileName": os.path.basename(f), "fileStatus": "PendingUpload", "description": "", "imageType": "Screenshot"} for f in files]
    # Pictures only, so no staged rollout. A rollout must be finalized by hand and blocks the next release.
    sub.setdefault("packageDeliveryOptions", {}).setdefault("packageRollout", {}).update(
        {"isPackageRollout": False, "packageRolloutPercentage": 0.0})
    upload = sub["fileUploadUrl"]
    call("PUT", f"/submissions/{sid}", sub)
    buf = io.BytesIO()
    with zipfile.ZipFile(buf, "w", zipfile.ZIP_STORED) as z:
        for f in files:
            z.write(f, os.path.basename(f))
    up = requests.put(upload.replace("+", "%2B"), data=buf.getvalue(), headers={"x-ms-blob-type": "BlockBlob"}, timeout=600)
    if up.status_code >= 300:
        raise RuntimeError(f"Picture upload failed ({up.status_code}).")
    call("POST", f"/submissions/{sid}/commit")
except Exception as e:
    try:
        call("DELETE", f"/submissions/{sid}")
        print("Removed the unfinished draft.")
    except Exception as e2:
        print("Could not remove the draft:", e2)
    sys.exit(str(e))
for _ in range(30):
    st = call("GET", f"/submissions/{sid}/status")
    if st["status"] != "CommitStarted":
        break
    time.sleep(20)
print("Status:", st["status"])
if "Failed" in st["status"]:
    sys.exit(json.dumps(st.get("statusDetails", {}).get("errors", []))[:800])
print("Sent. The new pictures show in the Microsoft Store once Microsoft has checked them.")
