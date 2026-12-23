#!/usr/bin/env python3
"""Cut the UI sheet into individual PNGs with real alpha."""

from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(Path(__file__).resolve().parent))
import prepare_haniko_sheets as ps  # noqa: E402
import prepare_haniko_boss as pb  # noqa: E402

SRC = Path(r"C:/Users/emanu/Desktop")
OUT = ROOT / "assets" / "soulhunters" / "ui"
OUT.mkdir(parents=True, exist_ok=True)


def main() -> None:
    sheet = ps.halve(Image.open(SRC / "Gemini_Generated_Image (2).png").convert("RGBA"))
    parts = pb.alpha_components(sheet, 7)
    parts.sort(key=lambda item: (item[0][1], item[0][0]))
    print("components:", [(b, im.size) for b, im in parts])
    named = {}
    for box, im in parts:
        x, y, _x1, _y1 = box
        w, h = im.size
        if w > 800 and h < 100:
            if y < 450:
                key = "barra_jefe_fase1_roja"
            elif y < 600:
                key = "barra_jefe_fase2_turquesa"
            else:
                key = "barra_haniko_fondo"
        elif w > 400 and h > 200:
            key = "panel_pergamino" if x < 700 else "panel_controles"
        elif w > 170:
            key = "emblema_rombo_fase"
        else:
            key = "esquinero_piedra"
        named[key] = im
    for name, im in named.items():
        im.save(OUT / f"{name}.png", optimize=True)
        print("wrote", name, im.size)

    frame = ps.halve(Image.open(SRC / "Gemini_Generated_Image.png").convert("RGBA"))
    frame_parts = pb.alpha_components(frame, 1)
    frame_parts[0][1].save(OUT / "marco_barra_jefe.png", optimize=True)
    print("wrote marco_barra_jefe", frame_parts[0][1].size)


if __name__ == "__main__":
    main()
