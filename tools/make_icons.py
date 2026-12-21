#!/usr/bin/env python3
"""Generates FocusGuard's app icons and store graphics (needs Pillow).

    python3 tools/make_icons.py

Writes: Android launcher icons (src/android/.../mipmap-*), the iOS AppIcon
(src/ios/Runner/Assets.xcassets/AppIcon.appiconset), docs/store/icon-512.png and
docs/store/feature-graphic.png (Google Play).
"""
import json
import os
from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BG = (15, 20, 25)          # near-black, same as the block screen
TEAL = (94, 234, 212)      # accent
TEAL_DARK = (13, 148, 136)
SS = 4                     # supersampling for smooth edges


def shield_points(cx, cy, w, h):
    """A shield outline as a polygon (top flat with soft shoulders, pointed bottom)."""
    pts = []
    top, bottom = cy - h / 2, cy + h / 2
    left, right = cx - w / 2, cx + w / 2
    # top edge with small shoulders
    pts += [(cx, top), (right - w * 0.08, top + h * 0.10), (right, top + h * 0.16)]
    # right side curving to the point
    for i in range(1, 25):
        t = i / 24
        x = right - (right - cx) * (t ** 1.6)
        y = top + h * 0.16 + (bottom - top - h * 0.16) * t
        pts.append((x, y))
    # left side mirrored
    for x, y in reversed(pts[3:]):
        pts.append((2 * cx - x, y))
    pts += [(left, top + h * 0.16), (left + w * 0.08, top + h * 0.10)]
    return pts


def icon(size, rounded=False):
    s = size * SS
    img = Image.new("RGB", (s, s), BG)
    d = ImageDraw.Draw(img)
    cx, cy = s / 2, s / 2 + s * 0.01
    d.polygon(shield_points(cx, cy, s * 0.56, s * 0.64), fill=TEAL)
    # crescent moon inside the shield: a disc minus an offset disc
    r = s * 0.15
    moon = Image.new("L", (s, s), 0)
    md = ImageDraw.Draw(moon)
    md.ellipse([cx - r, cy - r * 1.05 - s * 0.01, cx + r, cy + r * 0.95 - s * 0.01], fill=255)
    md.ellipse([cx - r * 0.35, cy - r * 1.3 - s * 0.01, cx + r * 1.55, cy + r * 0.7 - s * 0.01], fill=0)
    img.paste(BG, (0, 0), moon)
    img = img.resize((size, size), Image.LANCZOS)
    if rounded:
        mask = Image.new("L", (size, size), 0)
        ImageDraw.Draw(mask).rounded_rectangle([0, 0, size - 1, size - 1], radius=size * 0.22, fill=255)
        out = Image.new("RGBA", (size, size), (0, 0, 0, 0))
        out.paste(img, (0, 0), mask)
        return out
    return img


def save(img, *parts):
    path = os.path.join(ROOT, *parts)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    img.save(path)
    print("wrote", os.path.relpath(path, ROOT))


def font(size, bold=False):
    for p in ["/System/Library/Fonts/Supplemental/Arial Bold.ttf" if bold else "/System/Library/Fonts/Supplemental/Arial.ttf",
              "/System/Library/Fonts/Helvetica.ttc"]:
        if os.path.exists(p):
            return ImageFont.truetype(p, size)
    return ImageFont.load_default()


# Android launcher icons (square, the launcher applies its own mask)
for folder, px in {"mdpi": 48, "hdpi": 72, "xhdpi": 96, "xxhdpi": 144, "xxxhdpi": 192}.items():
    save(icon(px), "src/android/app/src/main/res", f"mipmap-{folder}", "ic_launcher.png")

# iOS: one 1024 icon, no transparency, iOS rounds it
set_dir = "src/ios/Runner/Assets.xcassets/AppIcon.appiconset"
save(icon(1024), set_dir, "Icon-1024.png")
with open(os.path.join(ROOT, set_dir, "Contents.json"), "w") as f:
    json.dump({
        "images": [{"filename": "Icon-1024.png", "idiom": "universal", "platform": "ios", "size": "1024x1024"}],
        "info": {"author": "xcode", "version": 1},
    }, f, indent=2)

# Google Play store icon + feature graphic
save(icon(512), "docs/store/icon-512.png")
fg = Image.new("RGB", (1024, 500), BG)
fg.paste(icon(300, rounded=True), (70, 100), icon(300, rounded=True))
d = ImageDraw.Draw(fg)
d.text((420, 150), "FocusGuard", font=font(84, True), fill=(255, 255, 255))
d.text((422, 262), "Block the scroll. Keep the app.", font=font(38), fill=TEAL)
d.text((422, 320), "Reels · Shorts · DMs · whole apps", font=font(28), fill=(160, 170, 178))
save(fg, "docs/store/feature-graphic.png")
