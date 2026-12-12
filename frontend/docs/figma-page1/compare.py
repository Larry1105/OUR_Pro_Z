"""Side-by-side + diff image of an app screenshot vs a Figma frame screenshot.

Usage: python -I compare.py <app_screenshot> <figma_png> <out_png> [--crop-bottom N]
- The app screenshot is resized to the Figma frame size (402x874).
- Output: [app | figma | diff] where diff highlights changed pixels in red.
- Prints the share of pixels that differ noticeably (0-100%).
"""
import sys

from PIL import Image, ImageChops, ImageOps

app_path, figma_path, out_path = sys.argv[1:4]
figma = Image.open(figma_path).convert("RGB")
size = figma.size
app = Image.open(app_path).convert("RGB").resize(size, Image.LANCZOS)

diff = ImageChops.difference(app, figma).convert("L")
mask = diff.point(lambda v: 255 if v > 40 else 0)
changed = sum(1 for v in mask.getdata() if v) / (size[0] * size[1]) * 100

base = ImageOps.grayscale(figma).convert("RGB").point(lambda v: int(v * 0.35 + 165))
red = Image.new("RGB", size, (230, 30, 30))
heat = Image.composite(red, base, mask)

w, h = size
out = Image.new("RGB", (w * 3 + 20, h), "white")
out.paste(app, (0, 0))
out.paste(figma, (w + 10, 0))
out.paste(heat, (w * 2 + 20, 0))
out.save(out_path)
print(f"changed={changed:.1f}% -> {out_path}")
