#!/usr/bin/env python3
"""Make sure the app has a macOS version in App Store Connect (CI only).

Apple will not take a Mac build until the app has a macOS version. This adds one
(version number taken from ios/project.yml, manual release) when it is missing,
and prints what is there. Safe to run again. It never submits anything.
"""
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from asc_listing import BUNDLE, call  # noqa: E402

root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
version = re.search(r'MARKETING_VERSION:\s*"([^"]+)"', open(f"{root}/ios/project.yml").read()).group(1)

app_id = call("GET", f"/v1/apps?filter[bundleId]={BUNDLE}")["data"][0]["id"]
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
