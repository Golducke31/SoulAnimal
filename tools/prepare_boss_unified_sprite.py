#!/usr/bin/env python3
"""Fuse the clean generated deer parts into ONE opaque sprite (no seams, no free pieces)."""

from __future__ import annotations

from PIL import Image, ImageDraw

from pathlib import Path

ROOT = Path(r"C:/Users/emanu/Desktop/SoulAnimal-Hunters")
SRC = ROOT / "assets" / "soulhunters" / "boss" / "unified"
TMP = Path(r"C:/Users/emanu/WorkBuddy AI/2026-12-18-12-34-33/_tmp_hanikodos/generated")


def clear_checker(im: Image.Image) -> Image.Image:
    """Remove opaque checkerboard pixels (including pockets trapped in antlers)."""
    src = im.convert("RGBA")
    px = src.load()
    for y in range(src.height):
        for x in range(src.width):
            r, g, b, a = px[x, y]
            if a > 0 and min(r, g, b) > 170 and max(r, g, b) - min(r, g, b) < 18:
                px[x, y] = (r, g, b, 0)
    return src


def clean_alpha(im: Image.Image) -> Image.Image:
    r, g, b, a = im.split()
    return Image.merge("RGBA", (r, g, b, a.point(lambda v: 255 if v >= 128 else 0)))


def main() -> None:
    body = clear_checker(Image.open(SRC / "cuerpo_base.png"))
    head = clear_checker(Image.open(SRC / "cabeza_cuello.png"))
    ring = clear_checker(Image.open(SRC / "anillo_runico.png"))
    glow = clear_checker(Image.open(SRC / "runas_glow.png"))
    collar = clear_checker(Image.open(SRC / "collar.png"))
    panuelo = clear_checker(Image.open(SRC / "panuelo.png"))

    feet = (170, 340)
    canvas = Image.new("RGBA", (360, 390), (0, 0, 0, 0))

    # The rune ring is a separate node BEHIND the deer (not baked into the PNG).
    ring_center = (0, -295)

    # Body: origin at feet centre (from manifest).
    body_origin = (89, 258)
    canvas.alpha_composite(body, (feet[0] - body_origin[0], feet[1] - body_origin[1]))

    # Head+neck: tongue tip sinks into the chest/front of the torso.
    head_origin = (66, 203)
    tongue_tip = (-38, -128)
    canvas.alpha_composite(head, (round(feet[0] + tongue_tip[0] - head_origin[0]), round(feet[1] + tongue_tip[1] - head_origin[1])))

    # Collar wraps the neck base, cloth hangs from its front knot.
    collar_pos = (-46, -146)
    canvas.alpha_composite(collar, (round(feet[0] + collar_pos[0] - collar.width / 2), round(feet[1] + collar_pos[1] - collar.height / 2)))
    knot = (-42, -138)
    canvas.alpha_composite(panuelo, (round(feet[0] + knot[0] - 20), round(feet[1] + knot[1] - 2)))

    final = clean_alpha(canvas)
    bbox = final.getchannel("A").point(lambda v: 255 if v > 8 else 0).getbbox()
    final = final.crop(bbox)
    origin = (feet[0] - bbox[0], feet[1] - bbox[1])
    final.save(SRC / "ciervo_completo.png", optimize=True)
    glow.save(SRC / "runas_glow.png", optimize=True)
    print("ciervo_completo", final.size, "origin", origin, "ring_center_local", (ring_center[0] + origin[0], ring_center[1] + origin[1]))

    bg = Image.new("RGBA", final.size, (255, 0, 255, 255))
    bg.alpha_composite(final)
    bg.convert("RGB").save(TMP / "ciervo_completo_magenta.png")


if __name__ == "__main__":
    main()
