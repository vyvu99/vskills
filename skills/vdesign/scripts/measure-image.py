#!/usr/bin/env python3
"""Turn a reference image into things a designer can use, and say which way a design drifted from it.

  measure-image.py IMAGE                       measurements (JSON)
  measure-image.py --tokens IMAGE              starting design tokens read from the image:
                                               colour roles with contrast ratios, shadow, grain
  measure-image.py --compare REF SHOT [--board OUT.png]
                                               which way SHOT drifted from REF (e.g. "cooler, flatter"),
                                               and optionally a side-by-side board to look at

Needs Pillow; with the user's agreement `uv run --with pillow python3 measure-image.py ...` runs it without
installing into the project. Everything here is a second opinion for someone who has already looked at the
images: values are starting points and the compare tags are hints. A finished run exits 0 whatever it found;
missing Pillow, bad arguments or an unreadable file exit non-zero.
"""
import colorsys
import json
import sys
from collections import Counter

try:
    from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageOps, ImageStat
except ImportError:
    sys.exit("FAIL: Pillow is missing. Install it with: pip install pillow")

MAX_SIDE = 512
PALETTE_SIZE = 6


def open_rgb(path):
    """Apply the camera's EXIF rotation, and flatten transparency onto white (plain convert() turns it black)."""
    img = ImageOps.exif_transpose(Image.open(path))
    if img.mode.startswith("I"):  # 16-bit gray: convert() clips it to white instead of scaling it down
        img = img.convert("I").point(lambda v: v * (1 / 256)).convert("L")
    img = img.convert("RGBA")
    return Image.alpha_composite(Image.new("RGBA", img.size, (255, 255, 255, 255)), img).convert("RGB")


def load(path):
    img = open_rgb(path)
    img.thumbnail((MAX_SIDE, MAX_SIDE))
    return img


def hexa(rgb):
    return "#%02x%02x%02x" % tuple(int(round(c)) for c in rgb)


def rel_lum(rgb):
    def f(c):
        c /= 255
        return c / 12.92 if c <= 0.03928 else ((c + 0.055) / 1.055) ** 2.4
    r, g, b = (f(c) for c in rgb)
    return 0.2126 * r + 0.7152 * g + 0.0722 * b


def contrast(a, b):
    hi, lo = sorted((rel_lum(a), rel_lum(b)), reverse=True)
    return (hi + 0.05) / (lo + 0.05)


def mix(a, b, t):
    return tuple(x + (y - x) * t for x, y in zip(a, b))


def saturation(rgb):
    return colorsys.rgb_to_hsv(*(c / 255 for c in rgb))[1]


def measure(path):
    img = load(path)
    gray = img.convert("L")
    w, h = img.size
    px = list(gray.getdata())
    n = len(px)
    srt = sorted(px)
    quant = img.quantize(colors=PALETTE_SIZE, method=Image.Quantize.MEDIANCUT)
    pal = quant.getpalette()[: PALETTE_SIZE * 3]
    palette = [{"hex": hexa(pal[i * 3 : i * 3 + 3]), "share": round(c / n, 3), "rgb": pal[i * 3 : i * 3 + 3]}
               for c, i in sorted(quant.getcolors(), reverse=True)]
    r, _, b = (s / 255 for s in ImageStat.Stat(img).mean)
    total = sum(px)
    return {
        "palette": palette,
        "luminance_mean": round(sum(px) / n / 255, 3),
        "tonal_range": round((srt[int(n * 0.95) - 1] - srt[int(n * 0.05)]) / 255, 3),
        "warmth": round(r - b, 3),
        "saturation": round(ImageStat.Stat(img.convert("HSV").split()[1]).mean[0] / 255, 3),
        # An all-black image has no light to place, so it reads as centred, not as lit from the top left.
        "light_centroid": [round(sum((i % w) * v for i, v in enumerate(px)) / total / max(w - 1, 1), 3),
                           round(sum((i // w) * v for i, v in enumerate(px)) / total / max(h - 1, 1), 3)] if total else [0.5, 0.5],
        "dominant_color_share": palette[0]["share"],
        "detail": round(ImageStat.Stat(gray.filter(ImageFilter.FIND_EDGES)).mean[0] / 255, 3),
        "grain": round(ImageStat.Stat(ImageChops.difference(gray, gray.filter(ImageFilter.GaussianBlur(2)))).mean[0] / 255, 3),
    }


def find_accent(path, bg, fallback):
    """Most vivid colour that covers at least 0.2% of the image. Counts raw pixels in 16-level bins instead of
    reusing the main palette, because on a mostly white image a small accent (one highlighted bar) gets merged
    into its neighbours by the quantizer."""
    img = load(path)
    bins = Counter((r // 16, g // 16, b // 16) for r, g, b in img.getdata())
    n = img.width * img.height
    best, best_score = None, 0
    for (r, g, b), count in bins.items():
        c = (r * 16 + 8, g * 16 + 8, b * 16 + 8)
        share = count / n
        score = saturation(c) * (share ** 0.5)
        if share >= 0.002 and sum((x - y) ** 2 for x, y in zip(c, bg)) ** 0.5 > 40 and score > best_score:
            best, best_score = c, score
    return best or fallback


def tokens(path):
    m = measure(path)
    pal = [tuple(c["rgb"]) for c in m["palette"]]
    bg = pal[0]
    others = [c for c in pal[1:] if contrast(c, bg) >= 4.5]
    text = max(others, key=lambda c: contrast(c, bg)) if others else \
        max([(0, 0, 0), (255, 255, 255)], key=lambda c: contrast(c, bg))
    accent = find_accent(path, bg, text)
    surface = mix(bg, text, 0.06)
    muted = mix(text, bg, 0.45)
    cx, cy = m["light_centroid"]
    vx, vy = cx - 0.5, cy - 0.5
    near_flat = (vx * vx + vy * vy) ** 0.5 < 0.03
    sx, sy = (0, 4) if near_flat else (round(-vx * 24), round(-vy * 24) or 2)
    alpha = round(min(0.4, 0.15 + 0.25 * m["tonal_range"]), 2)
    grain = round(min(0.12, m["grain"] * 2), 2) if m["grain"] > 0.01 else 0
    print(":root {")
    for name, c in [("bg", bg), ("surface", surface), ("text", text), ("muted", muted), ("accent", accent)]:
        print(f"  --{name}: {hexa(c)};")
    print(f"  --shadow: {sx}px {sy}px 16px rgba(0, 0, 0, {alpha});")
    print(f"  --grain-opacity: {grain};")
    print("}")
    print(f"/* text on bg {contrast(text, bg):.1f}:1, muted on bg {contrast(muted, bg):.1f}:1, accent on bg {contrast(accent, bg):.1f}:1 */")
    print(f"/* light comes from {' and '.join(p for p in (('left' if vx < -0.03 else 'right' if vx > 0.03 else ''), ('above' if vy < -0.03 else 'below' if vy > 0.03 else '')) if p) or 'the front (no clear side)'};"
          f" shadow is cast the opposite way. Starting values, adjust by eye. */")
    if contrast(accent, bg) < 3:
        print("/* accent is under 3:1 on bg: use it for fills, bars and highlights, never for text or thin lines */")
    if contrast(muted, bg) < 4.5:
        print("/* muted text is under 4.5:1: use it for large or decorative text only */")


def compare(ref_path, shot_path, board=None):
    ref, shot = measure(ref_path), measure(shot_path)

    def d(key):
        return shot[key] - ref[key]

    hints = []
    if abs(d("warmth")) > 0.10:
        hints.append("warmer than the reference: pull the palette toward cool" if d("warmth") > 0 else "cooler than the reference: warm the palette up")
    if abs(d("luminance_mean")) > 0.10:
        hints.append("brighter overall: darken the base" if d("luminance_mean") > 0 else "darker overall: lift the base")
    if abs(d("tonal_range")) > 0.15:
        hints.append("more contrast between lightest and darkest: soften" if d("tonal_range") > 0 else "flatter: widen the gap between lightest and darkest")
    if abs(d("saturation")) > 0.12:
        hints.append("more saturated: mute the colours" if d("saturation") > 0 else "more muted: raise colour saturation")
    if abs(d("dominant_color_share")) > 0.15:
        hints.append("more empty space than the reference" if d("dominant_color_share") > 0 else "more crowded than the reference: add negative space")
    if abs(d("detail")) > 0.05:
        hints.append("busier: remove detail" if d("detail") > 0 else "flatter in detail: add edges, texture or structure")
    if abs(d("grain")) > 0.02:
        hints.append("grainier: reduce noise" if d("grain") > 0 else "cleaner: add film grain or noise")
    moved = sum((a - b) ** 2 for a, b in zip(ref["light_centroid"], shot["light_centroid"])) ** 0.5
    if moved > 0.20:
        hints.append("the bright mass sits in a different part of the frame: rebalance light")
    missing = [c for c in ref["palette"][:3]
               if min(sum((x - y) ** 2 for x, y in zip(c["rgb"], s["rgb"])) ** 0.5 / 441.7 for s in shot["palette"]) > 0.12]
    for c in missing:
        hints.append(f"reference colour {c['hex']} ({round(c['share'] * 100)}% of the image) has no match in the result")
    print("\n".join(f"- {h}" for h in hints) if hints else "- no large drift on any measured axis")
    print("(hints only: look at both images before acting on them)")
    if board:
        make_board(ref_path, shot_path, ref, shot, board)
        print(f"board: {board}")


def make_board(ref_path, shot_path, ref, shot, out, height=360):
    tiles = []
    ref_size = open_rgb(ref_path).size
    for path, m in ((ref_path, ref), (shot_path, shot)):
        im = open_rgb(path)
        # A full-page screenshot would shrink to an unreadable sliver: keep its top, at the reference's proportions.
        im = im.crop((0, 0, im.width, min(im.height, round(im.width * ref_size[1] / ref_size[0]))))
        im = im.resize((max(1, int(im.width * height / im.height)), height))
        tiles.append((im, m))
    width = sum(t.width for t, _ in tiles) + 30
    canvas = Image.new("RGB", (width, height + 90), (24, 24, 24))
    draw = ImageDraw.Draw(canvas)
    x = 10
    for label, (im, m) in zip(("reference", "result"), tiles):
        canvas.paste(im, (x, 24))
        draw.text((x, 6), label, fill=(230, 230, 230))
        sw = max(1, im.width // PALETTE_SIZE)
        for i, c in enumerate(m["palette"]):
            draw.rectangle([x + i * sw, height + 32, x + (i + 1) * sw - 2, height + 62], fill=tuple(c["rgb"]))
            draw.text((x + i * sw, height + 66), c["hex"], fill=(200, 200, 200))
        x += im.width + 10
    canvas.save(out)


if __name__ == "__main__":
    a = sys.argv[1:]
    if len(a) == 2 and a[0] == "--tokens":
        tokens(a[1])
    elif len(a) in (3, 5) and a[0] == "--compare" and (len(a) == 3 or a[3] == "--board"):
        compare(a[1], a[2], a[4] if len(a) == 5 else None)
    elif len(a) == 1 and not a[0].startswith("--"):
        print(json.dumps(measure(a[0]), indent=2))
    else:
        sys.exit(__doc__)
    sys.exit(0)
