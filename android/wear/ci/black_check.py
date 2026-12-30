"""Checks a watch screenshot against the Google Play Wear rule "use a black background".
Usage: black_check.py <picture.png> [<picture.png> ...]. Fails if any picture is not mostly black.
Looks only inside the round screen. A page is words and rings on black, so well over half is black."""
import sys
from PIL import Image

bad = 0
for path in sys.argv[1:]:
    im = Image.open(path).convert("RGB")
    w, h = im.size
    r = min(w, h) / 2
    black = total = 0
    px = im.load()
    for y in range(0, h, 2):
        for x in range(0, w, 2):
            if (x - w / 2) ** 2 + (y - h / 2) ** 2 > r * r: continue
            total += 1
            if max(px[x, y]) < 24: black += 1
    share = black / max(total, 1)
    ok = share >= 0.55
    print(f"{'ok ' if ok else 'NOT BLACK'} {path}: {share:.0%} black")
    if not ok: bad += 1
sys.exit(1 if bad else 0)
