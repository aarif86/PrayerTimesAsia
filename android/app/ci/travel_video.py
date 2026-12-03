"""Helpers for the phone emulator video: find a word on screen and tap it."""
import re, subprocess, sys, time, xml.etree.ElementTree as ET

def adb(*a):
    return subprocess.run(["adb", *a], capture_output=True, text=True).stdout

def dump():
    adb("shell", "uiautomator", "dump", "/sdcard/ui.xml")
    adb("pull", "/sdcard/ui.xml", "/tmp/ui.xml")
    return ET.parse("/tmp/ui.xml").getroot()

def find(root, words):
    for n in root.iter("node"):
        t = (n.get("text") or "") + " " + (n.get("content-desc") or "")
        if any(w.lower() in t.lower() for w in words):
            m = re.findall(r"\d+", n.get("bounds"))
            x1, y1, x2, y2 = map(int, m)
            return (x1 + x2) // 2, (y1 + y2) // 2, t.strip()
    return None

def tap(words, tries=12, scroll=True, quiet=False):
    for i in range(tries):
        hit = find(dump(), words)
        if hit:
            print("tap", hit[2][:60]); adb("shell", "input", "tap", str(hit[0]), str(hit[1])); time.sleep(2); return True
        if scroll and i % 2 == 1:
            adb("shell", "input", "swipe", "540", "1700", "540", "700", "400")
        time.sleep(1.5)
    if not quiet: print("NOT FOUND", words)
    return False

if __name__ == "__main__":
    ok = tap(sys.argv[1].split("|"), scroll=len(sys.argv) < 3)
    sys.exit(0 if ok else 1)
