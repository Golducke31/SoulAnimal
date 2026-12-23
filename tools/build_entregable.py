#!/usr/bin/env python3
"""Build the downloadable deliverable package for SoulAnimal:
  - contact sheets per category (Haniko strips, key poses, weapons, boss, VFX,
    enemies, environments, props, UI) with magenta background and labels
  - copies of all runtime PNGs + data/*.tres + index.json
  - docs/AUDITORIA_Y_PLAN_SOULANIMAL.md
Outputs docs/ENTREGABLE_ASSETS_SOULANIMAL.zip
"""
from __future__ import annotations
import zipfile
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[1]
ASSETS = ROOT / "assets" / "soulhunters"
SHOTS = ROOT / "tools" / "shots" / "entregable"
DOC = ROOT / "docs" / "AUDITORIA_Y_PLAN_SOULANIMAL.md"
ZIP_PATH = ROOT / "docs" / "ENTREGABLE_ASSETS_SOULANIMAL.zip"

GROUPS = {
    "haniko_strips": "haniko/*.png",
    "weapons": "weapons/*.png",
    "enemies": "enemies/*.png",
    "boss_unified": "boss/unified/*.png",
    "vfx": "vfx/*.png",
    "environment": "environment/*.png",
    "props": "props/*.png",
    "ui": "ui/*.png",
    "characters": "characters/*.png",
    "soulanimals": "soulanimals/*.png",
    "icons": "icons/*.png",
}


def sheet(name: str, pattern: str) -> Path | None:
    paths = sorted(ASSETS.glob(pattern))
    # Exclude key poses from the strips sheet (they are 860x640 one-offs).
    if name == "haniko_strips":
        paths = [p for p in paths if not p.name.startswith("haniko_")]
    if not paths:
        return None
    cell = 200
    label_h = 26
    cols = 6
    rows = (len(paths) + cols - 1) // cols
    board = Image.new("RGBA", (cols * cell, rows * (cell + label_h)), (255, 0, 255, 255))
    draw = ImageDraw.Draw(board)
    for i, p in enumerate(paths):
        r, c = divmod(i, cols)
        x, y = c * cell, r * (cell + label_h)
        im = Image.open(p).convert("RGBA")
        im.thumbnail((cell - 10, cell - 10), Image.Resampling.LANCZOS)
        board.alpha_composite(im, (x + (cell - im.width) // 2, y + (cell - im.height) // 2))
        draw.rectangle([x, y + cell, x + cell, y + cell + label_h], fill=(24, 20, 16, 255))
        draw.text((x + 4, y + cell + 6), p.name[:30], fill=(245, 235, 210, 255))
        draw.rectangle([x, y, x + cell - 1, y + cell + label_h - 1], outline=(80, 200, 180, 255), width=1)
    out = SHOTS / f"sheet_{name}.png"
    board.save(out)
    print(f"sheet {name}: {len(paths)} assets -> {out.name}")
    return out


def main():
    SHOTS.mkdir(parents=True, exist_ok=True)
    sheets = []
    for name, pattern in GROUPS.items():
        s = sheet(name, pattern)
        if s:
            sheets.append(s)
    # Also include the key-poses review board if present.
    for extra in ["key_poses_review.png", "reward_chest_review.png"]:
        p = ROOT / "tools" / "shots" / extra
        if p.exists():
            sheets.append(p)

    with zipfile.ZipFile(ZIP_PATH, "w", zipfile.ZIP_DEFLATED, compresslevel=6) as z:
        z.write(DOC, "AUDITORIA_Y_PLAN_SOULANIMAL.md")
        for s in sheets:
            z.write(s, f"contact_sheets/{s.name}")
        for p in sorted(ASSETS.rglob("*.png")):
            z.write(p, f"assets/{p.relative_to(ASSETS)}")
        for p in sorted((ROOT / "data").rglob("*.tres")):
            z.write(p, f"data/{p.relative_to(ROOT / 'data')}")
        z.write(ASSETS / "index.json", "assets/index.json")
    print("ZIP:", ZIP_PATH, round(ZIP_PATH.stat().st_size / 1e6, 2), "MB")


if __name__ == "__main__":
    main()