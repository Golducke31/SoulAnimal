#!/usr/bin/env python3
"""Import the reward chest (closed/open) with a shared canvas and base line.

Sources (C:/Users/emanu/Desktop):
  Gemini_Generated_Image_fad0903a6d52c17a.png -> cofre_cerrado.png
  2134.png                              -> cofre_abierto.png

Transparency: border-contiguous flood fill ONLY (never global white delete) so
the turquoise inner glow, the slot glow and the cyan gem reflections survive.
Both sprites share ONE canvas size and ONE base (bottom-of-box) line so the
closed -> open swap never moves the chest a single pixel on the floor.
"""
from __future__ import annotations

import json
import shutil
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))
import prepare_key_poses as kp  # reuse flood fill / bleed / premultiplied resize

SRC = Path(r"C:/Users/emanu/Desktop")
RAW = ROOT / "art-source" / "raw" / "reward_chest"
OUT = ROOT / "assets" / "soulhunters" / "props"
SHOTS = ROOT / "tools" / "shots"

SOURCES = {
    "cofre_cerrado": "Gemini_Generated_Image_fad0903a6d52c17a.png",
    "cofre_abierto": "2134.png",
}

PAD = 24
TARGET_CLOSED_H = 220.0  # content height in canvas px for the closed chest


def bbox(arr):
    ys, xs = np.where(arr[..., 3] > 16)
    return int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1


def main():
    RAW.mkdir(parents=True, exist_ok=True)
    OUT.mkdir(parents=True, exist_ok=True)
    crops = {}
    for name, src in SOURCES.items():
        sp = SRC / src
        shutil.copy(sp, RAW / f"{name}.png")
        arr = kp.load_rgba(sp)
        kp.remove_exterior_white(arr, name)
        x0, y0, x1, y1 = bbox(arr)
        crops[name] = arr[y0:y1, x0:x1].copy()

    closed_h = crops["cofre_cerrado"].shape[0]
    scale = TARGET_CLOSED_H / float(closed_h)
    resized = {}
    for name, crop in crops.items():
        ch, cw = crop.shape[:2]
        nw, nh = max(1, round(cw * scale)), max(1, round(ch * scale))
        resized[name] = kp.finish(kp.resize_premultiplied(crop, (nw, nh)))

    canvas_w = max(r.shape[1] for r in resized.values()) + 2 * PAD
    canvas_h = max(r.shape[0] for r in resized.values()) + 2 * PAD
    ground = canvas_h - PAD  # shared base line for both sprites

    meta = {"canvas": [canvas_w, canvas_h], "ground": ground, "sprite_scale": 0.40}
    for name, r in resized.items():
        canvas = np.zeros((canvas_h, canvas_w, 4), dtype=np.uint8)
        rh, rw = r.shape[:2]
        x0 = (canvas_w - rw) // 2
        y0 = ground - rh
        canvas[y0:y0 + rh, x0:x0 + rw] = r
        Image.fromarray(canvas, "RGBA").save(OUT / f"{name}.png")
        meta[name] = {"size": [rw, rh], "offset": [x0, y0]}
        print(f"{name}: content {rw}x{rh} offset=({x0},{y0}) canvas {canvas_w}x{canvas_h}")

    (OUT / "reward_chest.json").write_text(json.dumps(meta, indent=2), encoding="utf-8")

    # Magenta review board: closed + open side by side on a shared ground line.
    board = Image.new("RGBA", (canvas_w * 2 + 30, canvas_h + 40), (255, 0, 255, 255))
    for i, name in enumerate(["cofre_cerrado", "cofre_abierto"]):
        im = Image.open(OUT / f"{name}.png")
        board.alpha_composite(im, (10 + i * (canvas_w + 10), 10))
    from PIL import ImageDraw
    d = ImageDraw.Draw(board)
    d.line([(0, 10 + ground), (board.width, 10 + ground)], (0, 255, 255, 255), 2)
    board.save(SHOTS / "reward_chest_review.png")

    # index.json update
    idx_path = ROOT / "assets" / "soulhunters" / "index.json"
    idx = json.loads(idx_path.read_text(encoding="utf-8"))
    entries = idx if isinstance(idx, list) else idx.get("assets", [])
    for name in SOURCES:
        rel = f"props/{name}.png"
        if not any((e.get("path") if isinstance(e, dict) else e) == rel for e in entries):
            entries.append({"path": rel, "kind": "prop"})
    if isinstance(idx, list):
        idx = entries
    else:
        idx["assets"] = entries
    idx_path.write_text(json.dumps(idx, indent=2), encoding="utf-8")
    print("canvas", canvas_w, canvas_h, "ground", ground, "index entries", len(entries))


if __name__ == "__main__":
    main()