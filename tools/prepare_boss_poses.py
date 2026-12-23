#!/usr/bin/env python3
"""Normalize the three boss key poses (embestida, encabritado, stagger) to the
idle sprite canvas: transparent background, content height 331 px (same as
ciervo_completo.png), rear hooves resting on y=331 and a per-pose origin at the
horizontal center of the lowest 14 px of opaque pixels.

Sources:
  - Desktop/Gemini_Generated_Image (6).png -> pose_embestida.png
  - Desktop/Gemini_Generated_Image (5).png -> pose_encabritado.png
  - _tmp_hanikodos/stagger_cut_clean.png   -> pose_stagger.png (generated
    stagger pose already cut from its checkerboard background)
"""
from pathlib import Path
import sys
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets" / "soulhunters" / "boss" / "unified"
TMP = Path(r"C:/Users/emanu/WorkBuddy AI/2026-12-18-12-34-33/_tmp_hanikodos")
DESKTOP = Path(r"C:/Users/emanu/Desktop")

POSES = {
    "pose_embestida": DESKTOP / "Gemini_Generated_Image (6).png",
    "pose_encabritado": DESKTOP / "Gemini_Generated_Image (5).png",
    "pose_stagger": TMP / "stagger_cut_clean.png",
}


def build_pose(name: str, src: Path) -> tuple[int, int]:
    im = Image.open(src).convert("RGBA")
    bbox = im.getchannel("A").point(lambda v: 255 if v > 12 else 0).getbbox()
    crop = im.crop(bbox)
    r = crop.resize((round(crop.width * 331 / crop.height), 331), Image.Resampling.LANCZOS)
    a = r.getchannel("A").point(lambda v: 255 if v > 100 else 0)
    px = a.load()
    xs: list[int] = []
    for y in range(max(0, r.height - 14), r.height):
        for x in range(r.width):
            if px[x, y]:
                xs.append(x)
    cx = (min(xs) + max(xs)) // 2 if xs else r.width // 2
    canvas = Image.new("RGBA", (r.width + 40, 333), (0, 0, 0, 0))
    canvas.alpha_composite(r, (20, 0))
    canvas.save(OUT / f"{name}.png", optimize=True)
    return (20 + cx, 331)


def main() -> int:
    origins = {"ciervo_completo": (104, 331)}
    for name, src in POSES.items():
        if not src.exists():
            print(f"missing source for {name}: {src}", file=sys.stderr)
            return 1
        origins[name] = build_pose(name, src)
        size = Image.open(OUT / f"{name}.png").size
        print(f"{name}: canvas={size} origin={origins[name]}")
    print(origins)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
