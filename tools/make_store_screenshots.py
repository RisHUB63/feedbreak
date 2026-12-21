#!/usr/bin/env python3
"""Crops the phone screenshots in docs/screenshots to Google Play's limit (the long
side may not exceed twice the short side): 1080x2376 -> 1080x2160."""
import os
from PIL import Image
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
src, dst = os.path.join(root, "docs/screenshots"), os.path.join(root, "docs/store")
for i, name in enumerate(["1-onboarding.png", "2-home.png", "3-lock.png", "4-block-screen.png"], 1):
    im = Image.open(os.path.join(src, name)).convert("RGB")
    w, h = im.size
    im = im.crop((0, 99, w, 99 + 2160))  # drop the status bar and the gesture bar
    im.save(os.path.join(dst, f"phone-{i}.png"))
    print("wrote docs/store", f"phone-{i}.png", im.size)
