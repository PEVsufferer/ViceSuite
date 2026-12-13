# SPDX-License-Identifier: GPL-3.0-or-later
"""Generate ViceSuite assets (logo.png, app.ico, banner.png) for each mod repo.

usage: python make_assets.py <out-root> [Repo ...]   # writes <out-root>/<Repo>/assets/*
       python tools/make_assets.py .. ViceSuite         # regenerate this hub's assets/
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

SRC = Path(__file__).resolve().parent.parent / "assets" / "source"
MODS = {  # repo -> (source emblem, tagline)
    "VImenu": ("menu.png", "Trainer & Menu"),
    "ViceCam": ("cam.png", "Cinematic Freecam"),
    "ViceMon": ("mon.png", "Performance Telemetry"),
    "ViceDrive": ("drive.png", "Dash & Radio"),
    "ViceCrash": ("crash.png", "Crash Diagnostics & Hooking"),
    "ViceASI": ("ASI.png", "Core Plugin Loader"),
    "ViceSuite": ("suite.png", "DirectX 12 Modding Suite"),
}
NAVY, MAGENTA, SKY, CORAL, GOLD = (10, 13, 24), (255, 42, 133), (41, 194, 255), (255, 112, 143), (255, 176, 46)
NOISE, SOLID = 22, 60  # max-channel levels: below NOISE is background, above SOLID is fully opaque


def fit_badge(a: np.ndarray):
    """Least-squares circle through the sky-blue badge ring: (cx, cy, r)."""
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    ys, xs = np.nonzero((b > 170) & (g > 110) & (r < 120))
    rng = np.random.default_rng(0)
    w = a.shape[1]
    best, keep = 0, None
    for _ in range(600):  # RANSAC: the ring is the circle with most blue pixels on it, other blue art is noise
        i = rng.choice(xs.size, 3, replace=False)
        A = np.column_stack([xs[i], ys[i], np.ones(3)]).astype(np.float64)
        try:
            c = np.linalg.solve(A, (xs[i] ** 2 + ys[i] ** 2).astype(np.float64))
        except np.linalg.LinAlgError:
            continue
        cx, cy = c[0] / 2, c[1] / 2
        rad = np.sqrt(max(c[2] + cx * cx + cy * cy, 0))
        if not 0.12 * w < rad < 0.4 * w:
            continue
        inl = np.abs(np.hypot(xs - cx, ys - cy) - rad) < 0.015 * rad
        if inl.sum() > best:
            best, keep = inl.sum(), inl
    assert keep is not None, "no badge ring found"
    for _ in range(2):  # least-squares refine on the inliers
        x, y = xs[keep].astype(np.float64), ys[keep].astype(np.float64)
        c = np.linalg.lstsq(np.column_stack([x, y, np.ones_like(x)]), x * x + y * y, rcond=None)[0]
        cx, cy = c[0] / 2, c[1] / 2
        rad = np.sqrt(c[2] + cx * cx + cy * cy)
        keep = np.abs(np.hypot(xs - cx, ys - cy) - rad) < 0.02 * rad
    return cx, cy, rad


def key_out(path: Path) -> Image.Image:
    a = np.asarray(Image.open(path).convert("RGB")).astype(np.float32)
    cx, cy, rad = fit_badge(a)
    yy, xx = np.mgrid[0:a.shape[0], 0:a.shape[1]]
    inside = np.hypot(xx - cx, yy - cy) < rad * 0.98  # everything inside the badge stays opaque, dark shadows included
    # shortcut: dark lettering on ribbons that overhang the ring is keyed too (shows through on light pages); add a ribbon mask if a light theme needs it.
    lum = a.max(axis=-1)
    # Outside the badge, un-multiply against black so the neon glow fades out with no dark fringe or halo box.
    alpha = np.where(inside, 255.0, np.clip((lum - NOISE) * 255.0 / (SOLID - NOISE), 0, 255))
    col = np.where(inside[..., None], a, np.clip(a * 255.0 / np.maximum(alpha, 1.0)[..., None], 0, 255))
    return Image.fromarray(np.dstack([col, alpha]).astype(np.uint8), "RGBA")


def square_crop(im: Image.Image, pad=0.05) -> Image.Image:
    bbox = im.getchannel("A").point(lambda v: 255 if v > 96 else 0).getbbox()
    assert bbox, "emblem keyed out completely"
    im = im.crop(bbox)
    side = int(max(im.size) * (1 + 2 * pad))
    canvas = Image.new("RGBA", (side, side), (0, 0, 0, 0))
    canvas.paste(im, ((side - im.width) // 2, (side - im.height) // 2), im)
    return canvas


def font(names, size):
    for n in names:
        try:
            return ImageFont.truetype(f"C:/Windows/Fonts/{n}", size)
        except OSError:
            pass
    return ImageFont.load_default(size)


def banner(logo: Image.Image, suite: Image.Image, name: str, tagline: str) -> Image.Image:
    W, H = 1280, 420
    bg = Image.new("RGB", (W, H), NAVY)
    d = ImageDraw.Draw(bg)
    # Sunset glow behind the emblem.
    glow = Image.new("L", (W, H), 0)
    ImageDraw.Draw(glow).ellipse((20, 0, 460, 440), fill=90)
    glow = glow.filter(ImageFilter.GaussianBlur(70))
    bg = Image.composite(Image.new("RGB", (W, H), CORAL), bg, glow)
    d = ImageDraw.Draw(bg)
    # Horizon stripes: magenta -> sky gradient lines along the bottom.
    for i in range(6):
        t = i / 5
        c = tuple(int(MAGENTA[k] * (1 - t) + SKY[k] * t) for k in range(3))
        y = H - 70 + i * 11
        d.rectangle((470, y, W - 60, y + 2 + (5 - i) // 2), fill=c)
    d.rectangle((0, 0, W, 5), fill=MAGENTA)
    d.rectangle((0, H - 4, W, H), fill=SKY)
    em = logo.resize((360, 360), Image.Resampling.LANCZOS)
    bg.paste(em, (60, 30), em)
    title = font(["bahnschrift.ttf", "segoeuib.ttf"], 112)
    sub = font(["segoeuib.ttf", "bahnschrift.ttf"], 36)
    small = font(["consola.ttf"], 24)
    d.text((480, 70), name, font=title, fill=(255, 255, 255))
    d.text((484, 200), tagline, font=sub, fill=SKY)
    if name == "ViceSuite":  # hub banner: every mod emblem instead of the "part of" badge
        for i, (src, _) in enumerate(m for r, m in MODS.items() if r != "ViceSuite"):
            em = square_crop(key_out(SRC / src)).resize((76, 76), Image.Resampling.LANCZOS)
            bg.paste(em, (480 + i * 92, 258), em)
        return bg
    d.text((486, 262), "part of", font=small, fill=GOLD)
    d.text((486 + d.textlength("part of ", font=small), 262), "ViceSuite", font=small, fill=MAGENTA)
    s = suite.resize((150, 150), Image.Resampling.LANCZOS)
    bg.paste(s, (W - 190, 30), s)
    return bg


def main(out_root: Path, only=()):
    suite = square_crop(key_out(SRC / "suite.png"))
    for repo, (src, tag) in MODS.items():
        if only and repo not in only:
            continue
        logo = square_crop(key_out(SRC / src))
        dst = out_root / repo / "assets"
        dst.mkdir(parents=True, exist_ok=True)
        logo512 = logo.resize((512, 512), Image.Resampling.LANCZOS)
        logo512.save(dst / "logo.png", optimize=True)
        logo.resize((256, 256), Image.Resampling.LANCZOS).save(
            dst / "app.ico", sizes=[(16, 16), (24, 24), (32, 32), (48, 48), (64, 64), (256, 256)])
        banner(logo, suite, repo, tag).save(dst / "banner.png", optimize=True)
        # self-check: transparent corners, opaque centre, every icon size present
        assert logo512.getpixel((2, 2))[3] == 0 and logo512.getpixel((256, 256))[3] == 255, repo
        assert sorted(Image.open(dst / "app.ico").info["sizes"]) == [(16, 16), (24, 24), (32, 32), (48, 48), (64, 64), (256, 256)], repo
        print(repo, "ok")


if __name__ == "__main__":
    main(Path(sys.argv[1]), sys.argv[2:])
