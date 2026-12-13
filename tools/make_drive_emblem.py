# SPDX-License-Identifier: GPL-3.0-or-later
"""Draw the ViceDrive source emblem (assets/source/drive.png) in the style of the other badges:
neon script title, sunset disc with a sky-blue ring, dark dial + equalizer silhouettes, cream ribbon.

usage: python tools/make_drive_emblem.py      # then: python tools/make_assets.py .. ViceDrive ViceSuite
"""
import math
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

N = 2048
OUT = Path(__file__).resolve().parent.parent / "assets" / "source" / "drive.png"
NAVY, MAGENTA, SKY, GOLD, CREAM = (10, 13, 24), (255, 42, 133), (41, 194, 255), (255, 176, 46), (246, 234, 208)
SIL = (22, 12, 34)  # silhouette colour


def font(names, size):
    for n in names:
        try:
            return ImageFont.truetype(f"C:/Windows/Fonts/{n}", size)
        except OSError:
            pass
    return ImageFont.load_default(size)


def glow(layer: Image.Image, radius: int, strength: float = 1.6) -> Image.Image:
    g = layer.filter(ImageFilter.GaussianBlur(radius))
    return Image.eval(g, lambda v: min(255, int(v * strength)))


def main():
    img = Image.new("RGB", (N, N), (0, 0, 0))
    cx, cy, r = N // 2, 1180, 640

    # Sunset disc: gold -> coral -> magenta -> violet, with navy scanlines across its lower half.
    disc = Image.new("RGB", (N, N))
    dd = ImageDraw.Draw(disc)
    stops = [(0.0, GOLD), (0.45, (255, 112, 90)), (0.75, MAGENTA), (1.0, (110, 26, 120))]
    for y in range(cy - r, cy + r + 1):
        t = (y - (cy - r)) / (2 * r)
        for (t0, c0), (t1, c1) in zip(stops, stops[1:]):
            if t0 <= t <= t1:
                k = (t - t0) / (t1 - t0)
                dd.line((0, y, N, y), fill=tuple(int(c0[i] + (c1[i] - c0[i]) * k) for i in range(3)))
                break
    for i in range(9):
        y = cy + 40 + i * 62
        dd.rectangle((0, y, N, y + 6 + i * 3), fill=NAVY)
    mask = Image.new("L", (N, N), 0)
    ImageDraw.Draw(mask).ellipse((cx - r, cy - r, cx + r, cy + r), fill=255)
    img.paste(disc, (0, 0), mask)

    d = ImageDraw.Draw(img)
    # Speedometer dial silhouette: thick arc, ticks, needle, hub.
    gx, gy, gr = cx, cy + 60, 430
    d.arc((gx - gr, gy - gr, gx + gr, gy + gr), 150, 390, fill=SIL, width=70)
    for k in range(13):
        a = math.radians(150 + k * 20)
        r0, r1 = gr - 70, gr - (150 if k % 2 == 0 else 115)
        d.line((gx + r0 * math.cos(a), gy + r0 * math.sin(a), gx + r1 * math.cos(a), gy + r1 * math.sin(a)),
               fill=SIL, width=26 if k % 2 == 0 else 16)
    # Equalizer bars inside the dial: the radio half of the mod.
    bars = [120, 190, 260, 170, 300, 220, 150, 240, 130]
    bw = 44
    x0 = gx - (len(bars) * (bw + 18)) // 2
    for i, h in enumerate(bars):
        x = x0 + i * (bw + 18)
        d.rounded_rectangle((x, gy + 160 - h, x + bw, gy + 160), 10, fill=SIL)

    # Neon needle (white core, magenta glow) from the hub towards ~7 o'clock -> 2 o'clock sweep end.
    a = math.radians(325)
    tip = (gx + (gr - 40) * math.cos(a), gy + (gr - 40) * math.sin(a))
    nl = Image.new("L", (N, N), 0)
    ImageDraw.Draw(nl).line((gx, gy, *tip), fill=255, width=30)
    img.paste(Image.new("RGB", (N, N), MAGENTA), (0, 0), glow(nl, 26))
    d.line((gx, gy, *tip), fill=(255, 236, 246), width=18)
    d.ellipse((gx - 62, gy - 62, gx + 62, gy + 62), fill=SIL)
    d.ellipse((gx - 24, gy - 24, gx + 24, gy + 24), fill=MAGENTA)

    # Sky-blue ring with glow (make_assets.py fits its circle to find the badge).
    ring = Image.new("L", (N, N), 0)
    ImageDraw.Draw(ring).ellipse((cx - r, cy - r, cx + r, cy + r), outline=255, width=30)
    img.paste(Image.new("RGB", (N, N), SKY), (0, 0), glow(ring, 22, 1.2))
    ImageDraw.Draw(img).ellipse((cx - r, cy - r, cx + r, cy + r), outline=SKY, width=30)

    # Neon script title above the badge.
    tf = font(["segoescb.ttf", "segoesc.ttf", "segoeuib.ttf"], 360)
    text = "ViceDrive"
    tl = Image.new("L", (N, N), 0)
    td = ImageDraw.Draw(tl)
    w = td.textlength(text, font=tf)
    pos = ((N - w) / 2, 140)
    td.text(pos, text, font=tf, fill=255, stroke_width=7, stroke_fill=255)
    img.paste(Image.new("RGB", (N, N), MAGENTA), (0, 0), glow(tl, 30, 1.4))
    img.paste(Image.new("RGB", (N, N), (255, 92, 168)), (0, 0), tl)
    core = tl.filter(ImageFilter.MinFilter(9))
    img.paste(Image.new("RGB", (N, N), (255, 214, 234)), (0, 0), core)

    # Cream ribbon across the bottom of the ring.
    d = ImageDraw.Draw(img)
    rf = font(["bahnschrift.ttf", "segoeuib.ttf"], 112)
    label = "DASH & RADIO"
    lw = d.textlength(label, font=rf)
    rw, rh = lw + 160, 170
    ry = cy + r - 120
    d.rounded_rectangle((cx - rw / 2, ry, cx + rw / 2, ry + rh), 26, fill=CREAM, outline=(60, 30, 40), width=8)
    d.text((cx - lw / 2, ry + 22), label, font=rf, fill=(36, 20, 30))

    OUT.parent.mkdir(parents=True, exist_ok=True)
    img.save(OUT, optimize=True)
    print("wrote", OUT)


if __name__ == "__main__":
    main()
