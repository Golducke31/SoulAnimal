#!/usr/bin/env python3
"""Replace the Guardian's idle and charge sprites with the 2026-12-22 art.

Normalises both new PNGs to the exact same canvas convention used by the other
boss poses (prepare_boss_poses.py): visible content 331 px tall, hooves on
y=331, 20 px transparent margin, origin at the horizontal centre of the lowest
14 px of opaque pixels. This keeps all four poses on one ground line and lets
POSE_CONFIG keep the rune ring at a constant height/size.

Sources (copied to art-source/raw/boss/):
  Gemini_Generated_Image_de056be904da4f4d.png -> ciervo_completo.png (idle)
  1313.png                                    -> pose_embestida.png (charge)
"""

from __future__ import annotations

import shutil
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
SRC = Path(r"C:/Users/emanu/Desktop")
RAW = ROOT / "art-source" / "raw" / "boss"
OUT = ROOT / "assets" / "soulhunters" / "boss" / "unified"
SHOTS = ROOT / "tools" / "shots"

SOURCES = {
    "ciervo_completo": "Gemini_Generated_Image_de056be904da4f4d.png",
    "pose_embestida": "1313.png",
}
CONTENT_H = 331
CANVAS_H = 333
PAD = 20


def premultiplied_resize(im: Image.Image, size: tuple[int, int]) -> Image.Image:
    """LANCZOS resize in premultiplied alpha: no white/grey edge fringes."""
    arr = np.array(im).astype(np.float32)
    a = arr[..., 3:4] / 255.0
    pm = np.concatenate([arr[..., :3] * a, arr[..., 3:4]], axis=-1)
    chans = []
    for i in range(4):
        ch = Image.fromarray(np.clip(pm[..., i], 0, 255).astype(np.uint8), "L")
        chans.append(np.array(ch.resize(size, Image.Resampling.LANCZOS)).astype(np.float32))
    res = np.stack(chans, axis=-1)
    ra = np.clip(res[..., 3:4], 1.0, 255.0)
    rgb = np.clip(res[..., :3] * 255.0 / ra, 0, 255)
    return Image.fromarray(np.concatenate([rgb, res[..., 3:4]], axis=-1).astype(np.uint8), "RGBA")


def build(name: str, filename: str) -> tuple[tuple[int, int], dict]:
    src_path = SRC / filename
    RAW.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(src_path, RAW / filename)
    im = Image.open(src_path).convert("RGBA")
    alpha = np.array(im)[:, :, 3]
    if float((alpha == 0).mean()) < 0.30:
        raise SystemExit(f"{name}: alpha channel is not real")
    bbox = im.getchannel("A").point(lambda v: 255 if v > 12 else 0).getbbox()
    crop = im.crop(bbox)
    width = max(1, round(crop.width * CONTENT_H / crop.height))
    resized = premultiplied_resize(crop, (width, CONTENT_H))
    canvas = Image.new("RGBA", (width + PAD * 2, CANVAS_H), (0, 0, 0, 0))
    canvas.alpha_composite(resized, (PAD, 0))
    # Origin: centre of the lowest 14 px of solid pixels (same as the other poses).
    arr = np.array(canvas)
    solid = arr[CONTENT_H - 14:CONTENT_H, :, 3] > 100
    xs = np.where(solid.any(axis=0))[0]
    origin = (int(round(float(xs.mean()))) if xs.size else width // 2 + PAD, CONTENT_H)
    target = OUT / f"{name}.png"
    canvas.save(target, optimize=True)
    # Body metric for proportion checks (brown/tan body pixels only).
    r, g, b, a = [arr[:, :, i].astype(np.int32) for i in range(4)]
    body = (a > 128) & (r > 70) & (r > g * 1.15) & (g > b * 1.05) & (r < 245)
    ys_b, xs_b = np.where(body)
    metrics = {
        "canvas": [canvas.width, canvas.height],
        "body_bbox": [int(xs_b.min()), int(ys_b.min()), int(xs_b.max()), int(ys_b.max())],
        "body_area": int(body.sum()),
        "source": filename,
    }
    print(f"{name}: canvas={canvas.width}x{canvas.height} origin={origin} body_area={metrics['body_area']}")
    return origin, metrics


def main() -> None:
    origins: dict[str, object] = {}
    metrics: dict[str, object] = {}
    for name, filename in SOURCES.items():
        origins[name], metrics[name] = build(name, filename)
    (OUT / "poses_new.json").write_text(
        '{"origins": ' + __import__("json").dumps(origins) + ',\n "metrics": '
        + __import__("json").dumps(metrics, indent=2) + "}\n",
        encoding="utf-8",
    )
    # Magenta review board of the two new runtime assets.
    board = Image.new("RGB", (sum(Image.open(OUT / f"{n}.png").width for n in SOURCES) + 40, 360), (255, 0, 255))
    x = 10
    for name in SOURCES:
        im = Image.open(OUT / f"{name}.png").convert("RGBA")
        bg = Image.new("RGBA", im.size, (255, 0, 255, 255))
        bg.alpha_composite(im)
        board.paste(bg.convert("RGB"), (x, 10))
        x += im.width + 20
    SHOTS.mkdir(parents=True, exist_ok=True)
    board.save(SHOTS / "boss_new_poses_review.png")
    print("wrote boss/unified/poses_new.json and tools/shots/boss_new_poses_review.png")


if __name__ == "__main__":
    main()
