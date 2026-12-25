#!/usr/bin/env python3
"""The macOS side of App Store Connect (CI only, by hand).

  MODE=ensure python3 tools/asc_mac.py   # make sure a macOS version exists (used before the build upload)
  MODE=read   python3 tools/asc_mac.py   # show the macOS version, its build, text and screenshots
  MODE=write  python3 tools/asc_mac.py   # fill text (EN/MS/ID), Mac screenshots, review note, pick the newest build
  MODE=submit python3 tools/asc_mac.py   # attach the newest processed build, send to App Review (manual, or RELEASE=auto)

Version number comes from ios/project.yml. Categories, age rating and privacy are
shared with the iPhone app and already set. Nothing reaches the Mac App Store until
the owner presses Release in App Store Connect after Apple approves.
"""
import glob
import hashlib
import os
import re
import sys
import time
import urllib.request

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from asc_listing import BUNDLE, LANGS, REVIEW_NOTES, SITE, boxes, call  # noqa: E402
from asc_submit import RELEASE_TYPE, WHATS_NEW  # noqa: E402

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
    # Work only on the version in ios/project.yml, never on one that is already live.
    mine = [v for v in have if v["attributes"]["versionString"] == version]
    # Apple allows one unsent version at a time. If an older one was never sent
    # (for example 1.2.4 still being prepared), give it the new number instead of
    # making another, which Apple refuses with 409.
    editable = ("PREPARE_FOR_SUBMISSION", "DEVELOPER_REJECTED", "REJECTED", "METADATA_REJECTED", "INVALID_BINARY")
    if not mine:
        old = [v for v in have if v["attributes"]["appStoreState"] in editable]
        if old:
            o = old[0]
            print("Renaming the unsent macOS version", o["attributes"]["versionString"], "to", version)
            r = call("PATCH", f"/v1/appStoreVersions/{o['id']}", {"data": {
                "type": "appStoreVersions", "id": o["id"], "attributes": {"versionString": version}}})
            mine = [r["data"]]
    if not mine:
        r = call("POST", "/v1/appStoreVersions", {"data": {
            "type": "appStoreVersions",
            "attributes": {"platform": "MAC_OS", "versionString": version, "releaseType": "MANUAL"},
            "relationships": {"app": {"data": {"type": "apps", "id": app_id}}}}})
        print("Created the macOS version", version, r["data"]["id"])
        mine = [r["data"]]
    if MODE == "ensure":
        return
    v = mine[0]
    vid = v["id"]
    state = v["attributes"]["appStoreState"]
    if MODE in ("write", "submit") and state not in (
            "PREPARE_FOR_SUBMISSION", "DEVELOPER_REJECTED", "REJECTED", "METADATA_REJECTED", "INVALID_BINARY"):
        sys.exit(f"macOS {version} is {state}, so it can't be changed or sent. Nothing done.")
    locs = {l["attributes"]["locale"]: l for l in call("GET", f"/v1/appStoreVersions/{vid}/appStoreVersionLocalizations")["data"]}
    builds = call("GET", f"/v1/builds?filter[app]={app_id}&filter[preReleaseVersion.platform]=MAC_OS"
                         f"&filter[preReleaseVersion.version]={version}&sort=-uploadedDate&limit=5")["data"]
    for b in builds:
        a = b["attributes"]
        print(f"Build {a['version']} {a['processingState']} expired={a.get('expired')} {b['id']}")
    print("Locales:", list(locs))
    if MODE == "read":
        return

    if MODE == "write":
        call("PATCH", f"/v1/appStoreVersions/{vid}", {"data": {"type": "appStoreVersions", "id": vid,
            "attributes": {"copyright": "2026 Nasar Pte Ltd", "releaseType": RELEASE_TYPE}}})
        for lang, locale in LANGS.items():
            locale = locale or primary
            b = boxes(lang)
            va = {"description": mac_words(b["Description"], lang), "keywords": b["Keywords"],
                  "promotionalText": mac_words(b["Promotional text"], lang), "supportUrl": SITE, "marketingUrl": SITE}
            if WHATS_NEW.get(lang):
                va["whatsNew"] = mac_words(WHATS_NEW[lang], lang)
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
        # Attach the newest processed build, so a rejected binary (INVALID_BINARY) is replaced in the same run.
        want = os.environ.get("BUILD", "").strip()
        valid = []
        # With BUILD set, wait (up to an hour) for that build to be uploaded and processed by Apple.
        for _ in range(120 if want else 1):
            builds = call("GET", f"/v1/builds?filter[app]={app_id}&filter[preReleaseVersion.platform]=MAC_OS"
                                 f"&filter[preReleaseVersion.version]={version}&sort=-uploadedDate&limit=10")["data"]
            valid = [b for b in builds if b["attributes"]["processingState"] == "VALID" and not b["attributes"].get("expired")
                     and (not want or b["attributes"]["version"] == want)]
            bad = [b for b in builds if want and b["attributes"]["version"] == want
                   and b["attributes"]["processingState"] in ("FAILED", "INVALID")]
            if valid or bad:
                break
            print(f"Waiting for Mac build {want} to be uploaded and processed.")
            time.sleep(30)
        if not valid:
            sys.exit(f"Mac build {want or ''} is not ready. Nothing sent.")
        call("PATCH", f"/v1/appStoreVersions/{vid}/relationships/build",
             {"data": {"type": "builds", "id": valid[0]["id"]}})
        print("Picked build", valid[0]["attributes"]["version"])
        call("PATCH", f"/v1/appStoreVersions/{vid}", {"data": {"type": "appStoreVersions", "id": vid,
            "attributes": {"releaseType": RELEASE_TYPE}}})
        for locale, l in locs.items():
            text = WHATS_NEW.get(locale.split("-")[0])
            if text and (l["attributes"].get("whatsNew") or "").strip() != mac_words(text, locale.split("-")[0]):
                call("PATCH", f"/v1/appStoreVersionLocalizations/{l['id']}", {"data": {
                    "type": "appStoreVersionLocalizations", "id": l["id"],
                    "attributes": {"whatsNew": mac_words(text, locale.split("-")[0])}}})
                print("OK", locale, "what's new")
            # Shown so a refused send says what is missing.
            for field in ("description", "keywords", "supportUrl"):
                if not l["attributes"].get(field):
                    print("Missing", locale, field)
            if not text and not (l["attributes"].get("whatsNew") or "").strip():
                print("Missing", locale, "what's new")

        def new_submission():
            made = call("POST", "/v1/reviewSubmissions", {"data": {"type": "reviewSubmissions",
                "attributes": {"platform": "MAC_OS"},
                "relationships": {"app": {"data": {"type": "apps", "id": app_id}}}}})["data"]
            add_version(made["id"])
            return made

        def add_version(sub_id):
            call("POST", "/v1/reviewSubmissionItems", {"data": {"type": "reviewSubmissionItems",
                "relationships": {"reviewSubmission": {"data": {"type": "reviewSubmissions", "id": sub_id}},
                                  "appStoreVersion": {"data": {"type": "appStoreVersions", "id": vid}}}}})

        # Reuse a Mac submission that is still open (one left from the rejected build), or start one.
        open_subs = call("GET", f"/v1/reviewSubmissions?filter[app]={app_id}&filter[platform]=MAC_OS"
                                f"&filter[state]=READY_FOR_REVIEW,UNRESOLVED_ISSUES")["data"]
        left_over = False
        if open_subs:
            sub = open_subs[0]
            left_over = sub["attributes"].get("state") == "UNRESOLVED_ISSUES"
            print("Using the open Mac submission", sub["id"], sub["attributes"].get("state"))
            items = call("GET", f"/v1/reviewSubmissions/{sub['id']}/items")["data"]
            for item in items:
                print("Item", item["id"], item["attributes"].get("state"))
                # Apple keeps refusing the submission until the rejected item is marked as fixed.
                if item["attributes"].get("state") == "REJECTED":
                    try:
                        call("PATCH", f"/v1/reviewSubmissionItems/{item['id']}", {"data": {
                            "type": "reviewSubmissionItems", "id": item["id"], "attributes": {"resolved": True}}})
                        print("Marked the rejected item as fixed")
                    except RuntimeError as e:  # carry on: the submission is replaced below if Apple still refuses it
                        print("Could not mark it as fixed:", e)
            if not items:
                add_version(sub["id"])
        else:
            sub = new_submission()
        # Apple needs a few minutes after a new build is attached before the version can be sent.
        for attempt in range(1, 21):
            try:
                call("PATCH", f"/v1/reviewSubmissions/{sub['id']}", {"data": {"type": "reviewSubmissions",
                    "id": sub["id"], "attributes": {"submitted": True}}})
                break
            except RuntimeError as e:
                if "not ready to be submitted" not in str(e) or attempt == 20:
                    st = call("GET", f"/v1/appStoreVersions/{vid}")["data"]["attributes"]["appStoreState"]
                    print("Version state now:", st)
                    raise
                if left_over and attempt == 6:
                    # Still refused: close the submission left from the rejected build and start a clean one.
                    call("PATCH", f"/v1/reviewSubmissions/{sub['id']}", {"data": {"type": "reviewSubmissions",
                        "id": sub["id"], "attributes": {"canceled": True}}})
                    for _ in range(20):
                        old = call("GET", f"/v1/reviewSubmissions/{sub['id']}")["data"]["attributes"].get("state")
                        if old not in ("CANCELING", "UNRESOLVED_ISSUES"):
                            break
                        time.sleep(15)
                    print("Closed the old submission, state", old)
                    sub = new_submission()
                    left_over = False
                    continue
                print(f"Apple says the version isn't ready yet (try {attempt} of 20). Waiting 30 seconds.")
                time.sleep(30)
        print(f"Sent macOS {version} to App Review.",
              "It goes live by itself once approved." if RELEASE_TYPE == "AFTER_APPROVAL" else "Release stays manual.")


if __name__ == "__main__":
    main()
