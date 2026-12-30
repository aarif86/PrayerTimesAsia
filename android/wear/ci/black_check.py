"""Checks a watch screenshot against the Google Play Wear rule "use a black background".
Usage: black_check.py <picture.png> [<picture.png> ...]. Fails if the page is not on black.
Looks only inside the round screen."""
import sys
from PIL import Image

bad = 0
for path in sys.argv[1:]:
    im = Image.open(path).convert("RGB")
    w, h = im.size
    r = min(w, h) / 2
    black = dim = total = 0
    px = im.load()
    for y in range(0, h, 2):
        for x in range(0, w, 2):
            if (x - w / 2) ** 2 + (y - h / 2) ** 2 > r * r: continue
            total += 1
            m = max(px[x, y])
            if m < 24: black += 1
            # A row or a chip is a dim tint on black; that is content, not the background.
            if m < 90: dim += 1
    total = max(total, 1)
    # The backdrop itself must be pure black (a dark navy one fails the first test), and
    # most of the page must be black or a dim row; rings, chips and words are the rest.
    ok = black / total >= 0.20 and dim / total >= 0.60
    print(f"{'ok ' if ok else 'NOT BLACK'} {path}: {black / total:.0%} black, {dim / total:.0%} black or dim")
    if not ok: bad += 1
sys.exit(1 if bad else 0)
