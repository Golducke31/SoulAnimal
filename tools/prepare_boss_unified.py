#!/usr/bin/env python3
"""Build unified boss sprites (baked at final size) + origin metadata."""

from __future__ import annotations

import json
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[1]
SRC = ROOT / "assets" / "soulhunters" / "boss"
OUT = ROOT / "assets" / "soulhunters" / "boss" / "unified"
OUT.mkdir(parents=True, exist_ok=True)

B = 0.28
L = 0.15
L_LOWER = 0.18
FAR_TINT = (0.68, 0.58, 0.52)


def soften_seam(image: Image.Image, center: tuple[int, int], radii: tuple[int, int], strength: int = 220, blur: float = 2.4) -> None:
    """Blend a local blurred copy over a joint so overlapping pieces lose their hard edge."""
    blurred = image.filter(ImageFilter.GaussianBlur(blur))
    mask = Image.new("L", image.size, 0)
    draw = ImageDraw.Draw(mask)
    cx, cy = center
    rx, ry = radii
    draw.ellipse((cx - rx, cy - ry, cx + rx, cy + ry), fill=strength)
    mask = mask.filter(ImageFilter.GaussianBlur(5))
    image.paste(blurred, (0, 0), mask)


def load(name: str) -> Image.Image:
    return Image.open(SRC / f"{name}.png").convert("RGBA")


def scaled(name: str, scale: float, tint: tuple[float, float, float] | None = None) -> Image.Image:
    im = load(name)
    im = im.resize((max(1, round(im.width * scale)), max(1, round(im.height * scale))), Image.Resampling.LANCZOS)
    if tint is not None:
        r, g, b, a = im.split()
        r = r.point(lambda v: int(v * tint[0]))
        g = g.point(lambda v: int(v * tint[1]))
        b = b.point(lambda v: int(v * tint[2]))
        im = Image.merge("RGBA", (r, g, b, a))
    return im


def paste(canvas: Image.Image, im: Image.Image, origin: tuple[int, int], at: tuple[float, float]) -> None:
    x = round(origin[0] + at[0] - im.width / 2)
    y = round(origin[1] + at[1] - im.height / 2)
    canvas.alpha_composite(im, (x, y))


def crop_with_origin(canvas: Image.Image, origin: tuple[int, int], pad: int = 4) -> tuple[Image.Image, list[int]]:
    bbox = canvas.getchannel("A").point(lambda v: 255 if v > 8 else 0).getbbox()
    x0 = max(0, bbox[0] - pad)
    y0 = max(0, bbox[1] - pad)
    x1 = min(canvas.width, bbox[2] + pad)
    y1 = min(canvas.height, bbox[3] + pad)
    return canvas.crop((x0, y0, x1, y1)), [origin[0] - x0, origin[1] - y0]


manifest: dict[str, dict] = {}

# 1) CuerpoBase: far legs, tail, torso, armor, near legs (feet origin at 200,340).
canvas = Image.new("RGBA", (400, 420), (0, 0, 0, 0))
feet = (200, 350)
for name, at in [
    ("front_upper_far", (-24, -95)), ("front_lower_b", (-26, -40)),
    ("hind_upper_far", (56, -108)), ("hind_lower_b", (54, -44)),
]:
    far_scale = L * 0.95 if "upper" in name else L_LOWER * 0.95
    paste(canvas, scaled(name, far_scale, FAR_TINT), feet, at)
paste(canvas, scaled("tail", B), feet, (72, -165))
paste(canvas, scaled("torso", B), feet, (0, -150))
paste(canvas, scaled("armor", B), feet, (0, -180))
for name, at in [
    ("front_upper_near", (-48, -95)), ("front_lower_a", (-50, -36)),
    ("hind_upper_near", (34, -104)), ("hind_lower", (32, -36)),
]:
    paste(canvas, scaled(name, L_LOWER if "lower" in name else L), feet, at)
body, body_origin = crop_with_origin(canvas, feet)
# Soften the shoulder/hip joints where the leg pieces overlap the torso.
soften_seam(body, (body_origin[0] + 46, body_origin[1] - 116), (20, 22), 170, 1.8)
# Fuse the knee "mannequin ball" contours on both hind legs.
soften_seam(body, (body_origin[0] + 31, body_origin[1] - 74), (18, 16), 245, 3.5)
soften_seam(body, (body_origin[0] + 55, body_origin[1] - 77), (15, 13), 225, 3.0)
body.save(OUT / "cuerpo_base.png", optimize=True)
manifest["cuerpo_base"] = {"file": "boss/unified/cuerpo_base.png", "size": list(body.size), "origin": body_origin}

# 2) CabezaCuello: neck + head, head's neck stump inserted into the neck cap.
feet = (200, 320)
neck_layer = Image.new("RGBA", (360, 420), (0, 0, 0, 0))
paste(neck_layer, scaled("neck", B), feet, (-52, -190))
head_layer = Image.new("RGBA", (360, 420), (0, 0, 0, 0))
paste(head_layer, scaled("head", B * 1.08), feet, (-62, -244))
joint = (feet[0] - 46, feet[1] - 160)
combined = neck_layer.copy()
combined.alpha_composite(head_layer)
bbox = combined.getchannel("A").point(lambda v: 255 if v > 8 else 0).getbbox()
pad = 4
box = (max(0, bbox[0] - pad), max(0, bbox[1] - pad), min(360, bbox[2] + pad), min(420, bbox[3] + pad))
neck_crop = neck_layer.crop(box)
head_crop = head_layer.crop(box)
# Trim the brown neck hump that poked out behind the ear next to the halo.
trim = Image.new("L", neck_crop.size, 255)
ImageDraw.Draw(trim).ellipse((92 - 13, 92 - 20, 92 + 13, 92 + 20), fill=0)
trim = trim.filter(ImageFilter.GaussianBlur(5))
r, g, b, a = neck_crop.split()
a = ImageChops.multiply(a, trim)
neck_crop = Image.merge("RGBA", (r, g, b, a))
head_neck = neck_crop.copy()
head_neck.alpha_composite(head_crop)
head_origin = [joint[0] - box[0], joint[1] - box[1]]
junction_x = feet[0] - 45 - (joint[0] - head_origin[0])
junction_y = feet[1] - 201 - (joint[1] - head_origin[1])
soften_seam(head_neck, (junction_x, junction_y), (20, 16), 180, 2.0)
head_neck.save(OUT / "cabeza_cuello.png", optimize=True)
manifest["cabeza_cuello"] = {"file": "boss/unified/cabeza_cuello.png", "size": list(head_neck.size), "origin": head_origin}

# 3) Collar, panuelo, anillo (baked final size).
collar = scaled("collar", B * 1.20)
collar.save(OUT / "collar.png", optimize=True)
manifest["collar"] = {"file": "boss/unified/collar.png", "size": list(collar.size), "origin": [collar.width // 2, collar.height // 2]}

panuelo = scaled("ribbons", B * 1.05)
panuelo.save(OUT / "panuelo.png", optimize=True)
manifest["panuelo"] = {"file": "boss/unified/panuelo.png", "size": list(panuelo.size), "origin": [panuelo.width // 2, 2]}

halo = scaled("halo", B * 1.50)
halo.save(OUT / "anillo_runico.png", optimize=True)
manifest["anillo_runico"] = {"file": "boss/unified/anillo_runico.png", "size": list(halo.size), "origin": [halo.width // 2, halo.height // 2]}

# 4) RunasGlow: only the cyan runes of the halo, brightened.
raw = scaled("halo", B * 1.50)
px = raw.load()
for y in range(raw.height):
    for x in range(raw.width):
        r, g, b, a = px[x, y]
        if a > 0 and b > r * 1.12 and g > r * 1.05 and b > 110:
            px[x, y] = (min(255, int(g * 1.15)), min(255, int(b * 1.25)), 255, min(255, int(a * 1.15)))
        else:
            px[x, y] = (0, 0, 0, 0)
raw.save(OUT / "runas_glow.png", optimize=True)
manifest["runas_glow"] = {"file": "boss/unified/runas_glow.png", "size": list(raw.size), "origin": [raw.width // 2, raw.height // 2]}

# 5) Sombra: soft dark ellipse.
shadow = Image.new("RGBA", (220, 80), (0, 0, 0, 0))
d = ImageDraw.Draw(shadow)
d.ellipse((14, 16, 206, 64), fill=(0, 0, 0, 120))
shadow = shadow.filter(ImageFilter.GaussianBlur(7))
shadow.save(OUT / "sombra.png", optimize=True)
manifest["sombra"] = {"file": "boss/unified/sombra.png", "size": list(shadow.size), "origin": [110, 40]}

(OUT / "manifest.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")

lines = [
    "# GENERATED by tools/prepare_boss_unified.py — do not edit by hand.",
    "class_name SHBossUnified",
    "extends RefCounted",
    "",
    'const ART := "res://assets/soulhunters/boss/unified/"',
    "const PARTS := {",
]
for key, item in manifest.items():
    w, h = item["size"]
    ox, oy = item["origin"]
    lines.append(
        f'    "{key}": {{"texture": ART + "{key}.png", "size": Vector2({w}, {h}), "origin": Vector2({ox}, {oy})}},'
    )
lines.append("}")
(ROOT / "scripts" / "soulhunters" / "boss_unified_data.gd").write_text("\n".join(lines) + "\n", encoding="utf-8")

# Review board
board = Image.new("RGB", (1100, 620), (58, 62, 60))
draw = ImageDraw.Draw(board)
x = 20
for key in ["cuerpo_base", "cabeza_cuello", "collar", "panuelo", "anillo_runico", "runas_glow", "sombra"]:
    im = Image.open(OUT / f"{key}.png").convert("RGBA")
    thumb = im.copy()
    thumb.thumbnail((260, 250), Image.Resampling.LANCZOS)
    bg = Image.new("RGBA", thumb.size, (105, 105, 105, 255))
    bg.alpha_composite(thumb)
    board.paste(bg.convert("RGB"), (x, 30))
    draw.text((x, 8), f"{key} {im.size}", fill=(255, 255, 255))
    x += 300
    if x > 820:
        x = 20
        board.paste((58, 62, 60), (0, 0, 1100, 620))
# simpler separate stacked board
board = Image.new("RGB", (1100, 620), (58, 62, 60))
draw = ImageDraw.Draw(board)
positions = [(20, 30), (390, 30), (760, 30), (20, 330), (300, 330), (580, 330), (860, 330)]
for (key, (px, py)) in zip(["cuerpo_base", "cabeza_cuello", "collar", "panuelo", "anillo_runico", "runas_glow", "sombra"], positions):
    im = Image.open(OUT / f"{key}.png").convert("RGBA")
    thumb = im.copy()
    thumb.thumbnail((300, 250), Image.Resampling.LANCZOS)
    bg = Image.new("RGBA", thumb.size, (105, 105, 105, 255))
    bg.alpha_composite(thumb)
    board.paste(bg.convert("RGB"), (px, py))
    draw.text((px, py - 18), f"{key} {im.size}", fill=(255, 255, 255))
board.save(ROOT / "tools" / "shots" / "boss_unified_review.png")
print("unified boss sprites written:", {k: v["size"] for k, v in manifest.items()})
