#!/usr/bin/env python3
"""The macOS side of App Store Connect (CI only, by hand).

  MODE=ensure python3 tools/asc_mac.py   # make sure a macOS version exists (used before the build upload)
  MODE=read   python3 tools/asc_mac.py   # show the macOS version, its build, text and screenshots
  MODE=write  python3 tools/asc_mac.py   # fill text (EN/MS/ID), Mac screenshots, review note, pick the newest build
  MODE=submit python3 tools/asc_mac.py   # send the macOS version to App Review (manual release)

Version number comes from ios/project.yml. Categories, age rating and privacy are
shared with the iPhone app and already set. Nothing reaches the Mac App Store until
the owner presses Release in App Store Connect after Apple approves.
"""
import glob
import hashlib
import os
import re
import sys
import urllib.request

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from asc_listing import BUNDLE, LANGS, REVIEW_NOTES, SITE, boxes, call  # noqa: E402

MODE = os.environ.get("MODE", "ensure")
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
version = re.search(r'MARKETING_VERSION:\s*"([^"]+)"', open(f"{root}/ios/project.yml").read()).group(1)

MAC_NOTE = ("\n\nThis is the Mac version of the same app, built with Mac Catalyst. There is no account and "
            "nothing to sign in to. Location is used while the app is open to choose the official timetable "
            "for the user's country. The menu bar item shows the next prayer.")


def mac_words(text, lang):
    if lang == "en":
        return text.replace("your phone", "your Mac").replace("Your phone", "Your Mac")
    return text


def upload_set(vlid, files):
    sets = call("GET", f"/v1/appStoreVersionLocalizations/{vlid}/appScreenshotSets")["data"]
    s = next((x for x in sets if x["attributes"]["screenshotDisplayType"] == "APP_DESKTOP"), None)
    if s is None:
        s = call("POST", "/v1/appScreenshotSets", {"data": {"type": "appScreenshotSets",
            "attributes": {"screenshotDisplayType": "APP_DESKTOP"},
            "relationships": {"appStoreVersionLocalization": {"data": {"type": "appStoreVersionLocalizations", "id": vlid}}}}})["data"]
    for old in call("GET", f"/v1/appScreenshotSets/{s['id']}/appScreenshots")["data"]:
        call("DELETE", f"/v1/appScreenshots/{old['id']}")
    for path in files:
        blob = open(path, "rb").read()
        shot = call("POST", "/v1/appScreenshots", {"data": {"type": "appScreenshots",
            "attributes": {"fileName": os.path.basename(path), "fileSize": len(blob)},
            "relationships": {"appScreenshotSet": {"data": {"type": "appScreenshotSets", "id": s["id"]}}}}})["data"]
        for op in shot["attributes"]["uploadOperations"]:
            part = blob[op["offset"]:op["offset"] + op["length"]]
            req = urllib.request.Request(op["url"], data=part, method=op["method"],
                                         headers={h["name"]: h["value"] for h in op["requestHeaders"]})
            urllib.request.urlopen(req, timeout=120).read()
        call("PATCH", f"/v1/appScreenshots/{shot['id']}", {"data": {"type": "appScreenshots", "id": shot["id"],
            "attributes": {"uploaded": True, "sourceFileChecksum": hashlib.md5(blob).hexdigest()}}})


def main():
    app = call("GET", f"/v1/apps?filter[bundleId]={BUNDLE}")["data"][0]
    app_id, primary = app["id"], app["attributes"]["primaryLocale"]
    have = call("GET", f"/v1/apps/{app_id}/appStoreVersions?filter[platform]=MAC_OS&limit=10")["data"]
    for v in have:
        a = v["attributes"]
        print("macOS version", a["versionString"], a["appStoreState"], v["id"])
    if not have:
        r = call("POST", "/v1/appStoreVersions", {"data": {
            "type": "appStoreVersions",
            "attributes": {"platform": "MAC_OS", "versionString": version, "releaseType": "MANUAL"},
            "relationships": {"app": {"data": {"type": "apps", "id": app_id}}}}})
        print("Created the macOS version", version, r["data"]["id"])
        have = [r["data"]]
    if MODE == "ensure":
        return
    v = have[0]
    vid = v["id"]
    locs = {l["attributes"]["locale"]: l for l in call("GET", f"/v1/appStoreVersions/{vid}/appStoreVersionLocalizations")["data"]}
    builds = call("GET", f"/v1/builds?filter[app]={app_id}&filter[preReleaseVersion.platform]=MAC_OS&sort=-uploadedDate&limit=5")["data"]
    for b in builds:
        a = b["attributes"]
        print(f"Build {a['version']} {a['processingState']} expired={a.get('expired')} {b['id']}")
    print("Locales:", list(locs))
    if MODE == "read":
        return

    if MODE == "write":
        call("PATCH", f"/v1/appStoreVersions/{vid}", {"data": {"type": "appStoreVersions", "id": vid,
            "attributes": {"copyright": "2026 Nasar Pte Ltd", "releaseType": "MANUAL"}}})
        for lang, locale in LANGS.items():
            locale = locale or primary
            b = boxes(lang)
            va = {"description": mac_words(b["Description"], lang), "keywords": b["Keywords"],
                  "promotionalText": mac_words(b["Promotional text"], lang), "supportUrl": SITE, "marketingUrl": SITE}
            if locale in locs:
                vlid = locs[locale]["id"]
                call("PATCH", f"/v1/appStoreVersionLocalizations/{vlid}", {"data": {
                    "type": "appStoreVersionLocalizations", "id": vlid, "attributes": va}})
            else:
                vlid = call("POST", "/v1/appStoreVersionLocalizations", {"data": {
                    "type": "appStoreVersionLocalizations", "attributes": {"locale": locale, **va},
                    "relationships": {"appStoreVersion": {"data": {"type": "appStoreVersions", "id": vid}}}}})["data"]["id"]
            files = sorted(glob.glob(f"{root}/design/store/mac-app-store/en/mac-*.png"))
            upload_set(vlid, files)
            print("OK", locale, "text and", len(files), "Mac screenshots")
        valid = [b for b in builds if b["attributes"]["processingState"] == "VALID" and not b["attributes"].get("expired")]
        if not valid:
            sys.exit("No processed Mac build yet. Try again in a few minutes.")
        call("PATCH", f"/v1/appStoreVersions/{vid}/relationships/build",
             {"data": {"type": "builds", "id": valid[0]["id"]}})
        print("Picked build", valid[0]["attributes"]["version"])
        ra = {"notes": REVIEW_NOTES + MAC_NOTE, "demoAccountRequired": False, "contactEmail": "salam@prayertimes.asia",
              "contactFirstName": "Aarif", "contactLastName": "Raziff"}
        rd = call("GET", f"/v1/appStoreVersions/{vid}/appStoreReviewDetail").get("data")
        if rd:
            call("PATCH", f"/v1/appStoreReviewDetails/{rd['id']}", {"data": {"type": "appStoreReviewDetails", "id": rd["id"], "attributes": ra}})
        else:
            try:
                call("POST", "/v1/appStoreReviewDetails", {"data": {"type": "appStoreReviewDetails", "attributes": ra,
                     "relationships": {"appStoreVersion": {"data": {"type": "appStoreVersions", "id": vid}}}}})
            except RuntimeError:
                call("POST", "/v1/appStoreReviewDetails", {"data": {"type": "appStoreReviewDetails",
                     "attributes": {"notes": ra["notes"], "demoAccountRequired": False},
                     "relationships": {"appStoreVersion": {"data": {"type": "appStoreVersions", "id": vid}}}}})
        print("Done. Nothing was submitted for review.")
        return

    if MODE == "submit":
        sub = call("POST", "/v1/reviewSubmissions", {"data": {"type": "reviewSubmissions",
            "attributes": {"platform": "MAC_OS"},
            "relationships": {"app": {"data": {"type": "apps", "id": app_id}}}}})["data"]
        call("POST", "/v1/reviewSubmissionItems", {"data": {"type": "reviewSubmissionItems",
            "relationships": {"reviewSubmission": {"data": {"type": "reviewSubmissions", "id": sub["id"]}},
                              "appStoreVersion": {"data": {"type": "appStoreVersions", "id": vid}}}}})
        call("PATCH", f"/v1/reviewSubmissions/{sub['id']}", {"data": {"type": "reviewSubmissions", "id": sub["id"],
            "attributes": {"submitted": True}}})
        print("Sent the macOS version to App Review. Release stays manual.")


if __name__ == "__main__":
    main()
