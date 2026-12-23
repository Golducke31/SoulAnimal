#!/usr/bin/env python3
"""Copy the 2026-12-19 Haniko sheets and combine split parts into strips.

The generator delivered several animations in separate 2-frame sheets. This
script keeps the originals under art-source/raw/hanikodos and writes combined
strips (equal cell gaps) that tools/prepare_haniko_sheets.py can cut as usual.
"""

from __future__ import annotations

import shutil
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1]
SRC = Path(r"C:/Users/emanu/Desktop/hanikodos")
OUT = ROOT / "art-source" / "raw" / "hanikodos"
PAD = 24
# Large empty corridor between frames. After the pipeline halves the image
# there must still be >12 px of transparent columns so column_runs() never
# merges two sprites and fit_runs() never has to split one.
GAP = 640

FILES = {
    "gemini_01": "Gemini_Generated_Image (1).png",
    "gemini_02": "Gemini_Generated_Image (2).png",
    "gemini_03": "Gemini_Generated_Image (3).png",
    "gemini_04": "Gemini_Generated_Image (4).png",
    "gemini_05": "Gemini_Generated_Image (5).png",
    "gemini_06": "Gemini_Generated_Image (6).png",
    "gemini_07": "Gemini_Generated_Image (7).png",
    "gemini_08": "Gemini_Generated_Image (8).png",
    "gemini_09": "Gemini_Generated_Image (9).png",
    "gemini_10": "Gemini_Generated_Image (10).png",
    "gemini_11": "Gemini_Generated_Image (11).png",
    "gemini_12": "Gemini_Generated_Image (12).png",
    "gemini_13": "Gemini_Generated_Image (13).png",
    "gemini_14": "Gemini_Generated_Image (14).png",
    "gemini_15": "Gemini_Generated_Image (15).png",
    "gemini_base": "Gemini_Generated_Image.png",
}

SEMANTIC = {
    "gemini_01": "walk_side_p1",
    "gemini_07": "walk_side_p2",
    "gemini_10": "walk_side_f3_fix",
    "gemini_04": "run_side_p1",
    "gemini_05": "run_side_p2",
    "gemini_11": "run_side_f3_fix",
    "gemini_09": "attack_knife_p1",
    "gemini_02": "attack_knife_p2",
    "gemini_03": "attack_knife_p3",
    "gemini_12": "combo2_p1",
    "gemini_13": "combo2_p2",
    "gemini_14": "combo3_p1",
    "gemini_15": "combo3_p2",
    "gemini_06": "defense_p1",
    "gemini_base": "defense_p2",
    "gemini_08": "weapons_short_v2",
}

# output strip -> ordered (source key, frame count / selected frame indexes)
COMBINED = {
    "attack_side": [("gemini_09", 2), ("gemini_02", 2), ("gemini_03", 1)],
    "walk_side": [("gemini_01", 2), ("gemini_10", 1), ("gemini_07", [1])],
    "run_side": [("gemini_04", 2), ("gemini_11", 1), ("gemini_05", [1])],
    "react_side": [("gemini_06", 2), ("gemini_base", 2)],
    "combo2_side": [("gemini_12", 2), ("gemini_13", 2)],
    "combo3_side": [("gemini_14", 2), ("gemini_15", 2)],
}
# run_side: frames 1-2 from part 1, the corrected frame 3, and only the
# airborne frame 4 from part 2 (the original frame 3 was a near duplicate).


def alpha_runs(image: Image.Image, count: int) -> list[tuple[int, int, int, int]]:
    alpha = image.getchannel("A").point(lambda value: 255 if value > 60 else 0)
    width, height = image.size
    coverage = [alpha.crop((x, 0, x + 1, height)).getbbox() for x in range(width)]
    occupied = [0 if box is None else 1 for box in coverage]
    runs: list[list[int]] = []
    start = None
    gap = 0
    for x, value in enumerate(occupied):
        if value:
            if start is None:
                start = x
            gap = 0
        elif start is not None:
            gap += 1
            if gap > 40:
                runs.append([start, x - gap])
                start = None
    if start is not None:
        runs.append([start, width - 1])
    while len(runs) > count:
        gaps = [runs[i + 1][0] - runs[i][1] for i in range(len(runs) - 1)]
        index = gaps.index(min(gaps))
        runs[index] = [runs[index][0], runs[index + 1][1]]
        del runs[index + 1]
    while len(runs) < count:
        index = max(range(len(runs)), key=lambda i: runs[i][1] - runs[i][0])
        start, end = runs[index]
        cut = (start + end) // 2
        runs[index] = [start, cut]
        runs.insert(index + 1, [cut, end])
    boxes = []
    for start, end in runs:
        region = alpha.crop((start, 0, end + 1, height))
        box = region.getbbox()
        boxes.append((start + box[0], box[1], start + box[2], box[3]))
    return boxes


def combine(name: str, parts: list[tuple[str, object]]) -> None:
    crops = []
    for key, selection in parts:
        image = Image.open(OUT / (SEMANTIC[key] + ".png")).convert("RGBA")
        boxes = alpha_runs(image, selection if isinstance(selection, int) else 2)
        if isinstance(selection, list):
            boxes = [boxes[index] for index in selection]
        for box in boxes:
            crops.append(image.crop((box[0] - PAD, box[1] - PAD, box[2] + PAD, box[3] + PAD)))
    width = sum(crop.width for crop in crops) + GAP * (len(crops) - 1)
    height = max(crop.height for crop in crops)
    board = Image.new("RGBA", (width, height), (0, 0, 0, 0))
    x = 0
    for crop in crops:
        board.alpha_composite(crop, (x, 0))
        x += crop.width + GAP
    target = OUT / (name + ".png")
    board.save(target, optimize=True)
    print(f"combined {name}.png: {len(crops)} frames, {board.size}")


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    for key, filename in FILES.items():
        target = OUT / (SEMANTIC[key] + ".png")
        shutil.copyfile(SRC / filename, target)
    print(f"copied {len(FILES)} originals")
    for name, parts in COMBINED.items():
        combine(name, parts)
    # Quick visual check of the combined strips.
    preview = Image.new("RGB", (900, 60 * len(COMBINED)), (60, 64, 62))
    draw = ImageDraw.Draw(preview)
    for index, name in enumerate(COMBINED):
        image = Image.open(OUT / (name + ".png")).convert("RGBA")
        image.thumbnail((860, 48), Image.Resampling.LANCZOS)
        bg = Image.new("RGBA", image.size, (105, 105, 105, 255))
        bg.alpha_composite(image)
        preview.paste(bg.convert("RGB"), (30, index * 60 + 8))
        draw.text((4, index * 60 + 22), name, fill=(255, 255, 255))
    shots = ROOT / "tools" / "shots"
    shots.mkdir(parents=True, exist_ok=True)
    preview.save(shots / "hanikodos_combined_preview.png")


if __name__ == "__main__":
    main()
