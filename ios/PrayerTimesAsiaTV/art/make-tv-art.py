"""Makes the Apple TV icon layers and Top Shelf pictures from the iPhone icon (the logo never changes).
Run: python3 make-tv-art.py   (needs Pillow). Writes into ../Resources/Assets.xcassets."""
import json, os
from PIL import Image, ImageDraw, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, "../../PrayerTimesAsia/Resources/Assets.xcassets/AppIcon.appiconset/icon-1024.png")
OUT = os.path.join(HERE, "../Resources/Assets.xcassets")
BRAND = os.path.join(OUT, "App Icon & Top Shelf Image.brandassets")
icon = Image.open(SRC).convert("RGB")

# Back layer: the icon's own sky, taken from its left and right edges row by row.
prof = []
for y in range(1024):
    l, r = icon.getpixel((6, y)), icon.getpixel((1017, y))
    prof.append(tuple((a + b) // 2 for a, b in zip(l, r)))
sky = Image.new("RGB", (1024, 1024))
d = ImageDraw.Draw(sky)
for y, c in enumerate(prof):
    d.line([(0, y), (1024, y)], fill=c)

# Front layer: the compass disc only, with a clean round edge and transparent corners.
cx = cy = 512; R = 424
mask = Image.new("L", (4096, 4096), 0)
ImageDraw.Draw(mask).ellipse([(512 - R) * 4, (512 - R) * 4, (512 + R) * 4, (512 + R) * 4], fill=255)
mask = mask.resize((1024, 1024), Image.LANCZOS)
disc = icon.copy().convert("RGBA"); disc.putalpha(mask)

def fit_layer(w, h, scale_ratio):
    """Sky across the whole frame, disc centred."""
    back = sky.resize((w, w)).crop((0, (w - h) // 2, w, (w - h) // 2 + h)).convert("RGB")
    front = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    s = int(h * scale_ratio)
    dd = disc.crop((512 - R - 2, 512 - R - 2, 512 + R + 2, 512 + R + 2)).resize((s, s), Image.LANCZOS)
    front.alpha_composite(dd, ((w - s) // 2, (h - s) // 2))
    return back, front

def save(img, *parts):
    p = os.path.join(OUT, *parts); os.makedirs(os.path.dirname(p), exist_ok=True); img.save(p); return p

def wjson(obj, *parts):
    p = os.path.join(OUT, *parts); os.makedirs(os.path.dirname(p), exist_ok=True)
    json.dump(obj, open(p, "w"), indent=2)

info = {"author": "xcode", "version": 1}
B = "App Icon & Top Shelf Image.brandassets"
wjson({"info": info}, "Contents.json")

def stack(name, w, h, two_x):
    base = f"{B}/{name}.imagestack"
    wjson({"info": info, "layers": [{"filename": "Front.imagestacklayer"}, {"filename": "Back.imagestacklayer"}]}, base, "Contents.json")
    for layer, idx in (("Front", 0), ("Back", 1)):
        wjson({"info": info}, base, f"{layer}.imagestacklayer", "Contents.json")
        imgs = []
        for scale, mul in ((("1x", 1), ("2x", 2)) if two_x else (("1x", 1),)):
            b, f = fit_layer(w * mul, h * mul, 0.82)
            im = f if layer == "Front" else b
            fn = f"{layer.lower()}{'' if mul == 1 else '@2x'}.png"
            save(im, base, f"{layer}.imagestacklayer", "Content.imageset", fn)
            imgs.append({"idiom": "tv", "filename": fn, "scale": scale})
        wjson({"images": imgs, "info": info}, base, f"{layer}.imagestacklayer", "Content.imageset", "Contents.json")

stack("App Icon - Large", 1280, 768, False)
stack("App Icon - Small", 400, 240, True)

# Top Shelf: calm sky with the compass on the right, plain words on the left. No numbers that can go stale.
def shelf(name, w, h):
    from PIL import ImageFont
    bg, fr = fit_layer(w, h, 0.78)
    im = bg.convert("RGBA")
    # keep the disc on the right third
    im2 = Image.new("RGBA", (w, h)); s = fr.size
    fr_disc = fr.crop((int((w - h * .78) / 2), int(h * .11), int((w + h * .78) / 2), int(h * .89)))
    im.alpha_composite(fr_disc, (int(w * .66), int(h * .11)))
    dr = ImageDraw.Draw(im)
    def font(sz, bold=False):
        for p in ("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf" if bold else "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",):
            if os.path.exists(p): return ImageFont.truetype(p, sz)
        return ImageFont.load_default()
    dr.text((int(w * .07), int(h * .30)), "Prayer Times Asia", font=font(int(h * .12), True), fill=(236, 240, 250))
    dr.text((int(w * .07), int(h * .52)), "Free for real. No ads.", font=font(int(h * .06)), fill=(220, 178, 77))
    for scale, mul in (("1x", 1), ("2x", 2)):
        pass
    return im.convert("RGB")

for nm, w, h in (("Top Shelf Image", 1920, 720), ("Top Shelf Image Wide", 2320, 720)):
    base = f"{B}/{nm}.imageset"
    imgs = []
    for scale, mul in (("1x", 1), ("2x", 2)):
        im = shelf(nm, w * mul, h * mul)
        fn = f"shelf{'' if mul == 1 else '@2x'}.png"
        save(im, base, fn); imgs.append({"idiom": "tv", "filename": fn, "scale": scale})
    wjson({"images": imgs, "info": info}, base, "Contents.json")

wjson({"assets": [
    {"filename": "App Icon - Large.imagestack", "idiom": "tv", "role": "primary-app-icon", "size": "1280x768"},
    {"filename": "App Icon - Small.imagestack", "idiom": "tv", "role": "primary-app-icon", "size": "400x240"},
    {"filename": "Top Shelf Image Wide.imageset", "idiom": "tv", "role": "top-shelf-image-wide", "size": "2320x720"},
    {"filename": "Top Shelf Image.imageset", "idiom": "tv", "role": "top-shelf-image", "size": "1920x720"}],
    "info": info}, B, "Contents.json")
print("done")
