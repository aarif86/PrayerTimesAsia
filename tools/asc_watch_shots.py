#!/usr/bin/env python3
"""Add the Apple Watch screenshots to the waiting iPhone version (CI only, by hand).

Apple will not take an iPhone app with a Watch app inside for review without
Watch screenshots. Pictures come from design/store/app-store-watch/en/ (46 mm
Series 10 size, 416 x 496) and go on every language of the waiting version.
"""
import glob
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from asc_listing import BUNDLE, ROOT, call, upload_set  # noqa: E402

DISPLAY = os.environ.get("DISPLAY_TYPE", "APP_WATCH_SERIES_10")


def main():
    app_id = call("GET", f"/v1/apps?filter[bundleId]={BUNDLE}")["data"][0]["id"]
    versions = call("GET", f"/v1/apps/{app_id}/appStoreVersions?filter[platform]=IOS&limit=5")["data"]
    v = next(x for x in versions if x["attributes"]["appStoreState"] in
             ("PREPARE_FOR_SUBMISSION", "DEVELOPER_REJECTED", "REJECTED", "METADATA_REJECTED"))
    files = sorted(glob.glob(os.path.join(ROOT, "design/store/app-store-watch/en/*.png")))
    print("Version", v["attributes"]["versionString"], "pictures:", [os.path.basename(f) for f in files])
    for loc in call("GET", f"/v1/appStoreVersions/{v['id']}/appStoreVersionLocalizations")["data"]:
        upload_set(loc["id"], DISPLAY, files)
        print("OK", loc["attributes"]["locale"], DISPLAY, len(files))


if __name__ == "__main__":
    main()
