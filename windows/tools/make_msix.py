#!/usr/bin/env python3
"""Packs the built Windows app as an unsigned .msix for the Microsoft Store.

    python windows/tools/make_msix.py            (run on Windows, after `tauri build`)

The Store signs the package itself, so nothing needs a certificate from us.
The identity values come from Partner Center (Product identity). They are built in
below, and the repository variables MSSTORE_IDENTITY_NAME, MSSTORE_PUBLISHER and
MSSTORE_PUBLISHER_DISPLAY can override them.

MSSTORE_BUILD (set by the "Release to Microsoft Store" workflow to the run number) makes
the version major.minor.(1000 + BUILD).0, so every release is higher than the one before,
and higher than the 1.0.x versions that were uploaded by hand (1.0.3 was the last, 12 Dec 2026).
"""
import glob, os, pathlib, re, shutil, subprocess, sys
from PIL import Image

ROOT = pathlib.Path(__file__).resolve().parent.parent
EXE = ROOT / "src-tauri/target/release/prayer-times-asia-windows.exe"
OUT = ROOT / "dist"
STAGE = OUT / "msix-stage"

# The identity Partner Center gave us when the name "Prayer Times Asia" was reserved on 30 November 2026
# (Store ID 9PJP1C2L5CWB). These are public values that go in every package, not secrets.
identity = os.environ.get("MSSTORE_IDENTITY_NAME") or "NasarPteLtd.PrayerTimesAsia"
publisher = os.environ.get("MSSTORE_PUBLISHER") or "CN=FF3CDCFC-C40C-4752-9623-32F15578DE54"
publisher_display = os.environ.get("MSSTORE_PUBLISHER_DISPLAY") or "Nasar Pte Ltd"
version = re.search(r'"version":\s*"(\d+)\.(\d+)\.(\d+)"', (ROOT / "src-tauri/tauri.conf.json").read_text()).groups()
build = os.environ.get("MSSTORE_BUILD", "").strip()
if build:
    if not build.isdigit() or 1000 + int(build) > 65535:
        sys.exit(f"MSSTORE_BUILD must be a whole number up to 64535, got: {build}")
    # 1000 + run number keeps every automatic release above the hand-made uploads.
    version = (version[0], version[1], str(1000 + int(build)))
# The Store keeps the last part of the version for itself, it must be 0.
version4 = ".".join(version) + ".0"

if not EXE.exists():
    sys.exit(f"Build the app first (npx tauri build). Not found: {EXE}")

shutil.rmtree(STAGE, ignore_errors=True)
(STAGE / "Assets").mkdir(parents=True)
shutil.copy(EXE, STAGE / EXE.name)

# Logos from the app icon. The icon is a rounded square with see-through corners, so the
# small logos keep that shape (Windows 11 style) and the tiles sit on the app's navy.
icon = Image.open(ROOT / "src-tauri/icons/icon.png").convert("RGBA")
def logo(name, w, h, scale=0.8, plate=True):
    side = int(min(w, h) * scale)
    canvas = Image.new("RGBA", (w, h), (11, 15, 42, 255) if plate else (0, 0, 0, 0))
    art = icon.resize((side, side), Image.LANCZOS)
    canvas.paste(art, ((w - side) // 2, (h - side) // 2), art)
    canvas.save(STAGE / "Assets" / name)
logo("StoreLogo.png", 50, 50, 1.0, plate=False)
logo("Square44x44Logo.png", 44, 44, 1.0, plate=False)
# "unplated" copies so the taskbar and Start list show the rounded shape with no square behind it
for s in (16, 24, 32, 48, 256):
    for form in ("unplated", "lightunplated"):
        logo(f"Square44x44Logo.targetsize-{s}_altform-{form}.png", s, s, 1.0, plate=False)
logo("Square150x150Logo.png", 150, 150)
logo("Wide310x150Logo.png", 310, 150)

manifest = (ROOT / "msix/AppxManifest.xml").read_text(encoding="utf-8")
for key, value in {"IDENTITY_NAME": identity, "PUBLISHER": publisher, "PUBLISHER_DISPLAY": publisher_display, "VERSION": version4}.items():
    manifest = manifest.replace("{{" + key + "}}", value)
(STAGE / "AppxManifest.xml").write_text(manifest, encoding="utf-8")

kits = sorted(glob.glob(r"C:\Program Files (x86)\Windows Kits\10\bin\*\x64\makeappx.exe"))
if not kits:
    sys.exit("makeappx.exe (Windows SDK) not found")
OUT.mkdir(exist_ok=True)
target = OUT / f"PrayerTimesAsia_{version4}_x64.msix"
subprocess.run([kits[-1], "pack", "/o", "/d", str(STAGE), "/p", str(target)], check=True)
print("Made", target)
