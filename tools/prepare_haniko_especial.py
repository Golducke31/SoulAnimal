#!/usr/bin/env python3
"""Import the 2026-12-22 "Lluvia de Brasas" assets (Haniko charge pose + 5 VFX).

Input: six Gemini PNGs in C:/Users/emanu/Desktop (copied to art-source/raw/especial).
Output: runtime PNGs in assets/soulhunters/{haniko,vfx}, manifest_especial.json,
generated constants in scripts/soulhunters/brasa_data.gd and a magenta review
board in tools/shots/brasa_assets_review.png.

Transparency rules (requested):
- If a PNG comes with an opaque near-white background, remove ONLY the region
  connected to the outer border (flood fill from the edges). Never a global
  colour delete: that would eat the pale cores, the cream smoke of the
  explosion and the metal/cream tones inside the character.
- All six inputs already ship with a real alpha channel, so the flood fill is a
  safety net and reports 0 removed pixels.
- Bleed edge colours into fully transparent pixels so Godot's filtering /
  downscaling never drags the grey hidden RGB into the soft fire edges.
- Calibrate haniko_pose_carga.png to the idle sheet: same hood-to-boots height,
  same boot line and boots centre on the cell axis.
"""

from __future__ import annotations

import json
import shutil
from collections import deque
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1]
SRC = Path(r"C:/Users/emanu/Desktop")
RAW = ROOT / "art-source" / "raw" / "especial"
OUT = ROOT / "assets" / "soulhunters"
SHOTS = ROOT / "tools" / "shots"

SOURCES = {
    "haniko_pose_carga": "Gemini_Generated_Image_f85e43743767a677.png",
    "vfx_circulo_brasa": "Gemini_Generated_Image_f033e8cfbe8817e4.png",
    "vfx_lineas_carga": "Gemini_Generated_Image_f033e8hjbcfbe8817e4.png",
    "vfx_abanico_fuego": "assad.png",
    "vfx_lluvia_brasas": "Gemini_Generated_Image_f033e8cqwefbe8817e4.png",
    "vfx_estallido_brasa": "123123.png",
}

# Runtime VFX targets: the trimmed texture is resized so its largest side is
# this many pixels; in-game scales are authored against these sizes.
VFX_MAX_SIDE = {
    "vfx_circulo_brasa": 720,
    "vfx_lineas_carga": 640,
    "vfx_abanico_fuego": 800,
    "vfx_lluvia_brasas": 640,
    "vfx_estallido_brasa": 480,
}

# Charge pose cell: same 0.42 sprite scale as the idle sheet. Cell is tall and
# wide enough for the flared cape; ground line = cell_h - 28 (same 28 px bottom
# margin as every haniko sheet cell).
POSE_CELL = (580, 520)
POSE_GROUND = POSE_CELL[1] - 28

# Near-white test for the exterior flood fill (only fully transparent or
# near-white border-connected pixels are touched).
WHITE_MIN = 232
WHITE_CHROMA = 26


def load_rgba(path: Path) -> np.ndarray:
    return np.array(Image.open(path).convert("RGBA")).astype(np.uint8)


def remove_exterior_white(arr: np.ndarray, label: str) -> int:
    """Flood fill contiguous near-white pixels starting at the outer border.

    Only background that touches the canvas border is removed, so enclosed
    pale cores (fire, skin, smoke, knife highlights) stay untouched.
    """
    rgb = arr[..., :3].astype(np.int16)
    alpha = arr[..., 3]
    lo = rgb.min(axis=2)
    hi = rgb.max(axis=2)
    candidate = (alpha > 0) & (lo >= WHITE_MIN) & ((hi - lo) <= WHITE_CHROMA)
    if not candidate.any():
        return 0
    h, w = alpha.shape
    visited = np.zeros((h, w), dtype=bool)
    queue: deque[tuple[int, int]] = deque()
    for x in range(w):
        for y in (0, h - 1):
            if candidate[y, x] and not visited[y, x]:
                visited[y, x] = True
                queue.append((x, y))
    for y in range(h):
        for x in (0, w - 1):
            if candidate[y, x] and not visited[y, x]:
                visited[y, x] = True
                queue.append((x, y))
    while queue:
        cx, cy = queue.popleft()
        for nx, ny in ((cx + 1, cy), (cx - 1, cy), (cx, cy + 1), (cx, cy - 1)):
            if 0 <= nx < w and 0 <= ny < h and candidate[ny, nx] and not visited[ny, nx]:
                visited[ny, nx] = True
                queue.append((nx, ny))
    removed = int(visited.sum())
    if removed:
        arr[visited, 3] = 0
        arr[visited, :3] = 0
    print(f"flood-fill {label}: {removed} px de fondo blanco exterior eliminados")
    return removed


def bleed_transparent(rgb: np.ndarray, alpha: np.ndarray, iterations: int = 14) -> np.ndarray:
    """Extend edge colours into fully transparent pixels (alpha stays 0)."""
    rgb = rgb.astype(np.float32)
    known = alpha > 0
    if known.all():
        return rgb.astype(np.uint8)
    out = rgb.copy()
    out[~known] = 0.0
    for _ in range(iterations):
        acc = np.zeros_like(out)
        cnt = np.zeros(known.shape, dtype=np.float32)
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (1, -1), (-1, 1), (-1, -1)):
            k = np.roll(known, (dy, dx), axis=(0, 1))
            c = np.roll(out, (dy, dx), axis=(0, 1))
            acc += c * k[..., None]
            cnt += k
        fill = (~known) & (cnt > 0)
        if not fill.any():
            break
        out[fill] = acc[fill] / cnt[fill][:, None]
        known = known | fill
    return np.clip(out, 0, 255).astype(np.uint8)


def resize_premultiplied(arr: np.ndarray, size: tuple[int, int]) -> np.ndarray:
    """LANCZOS resize in premultiplied alpha (no dark/light edge fringes)."""
    src = arr.astype(np.float32)
    a = src[..., 3:4] / 255.0
    pm = np.concatenate([src[..., :3] * a, src[..., 3:4]], axis=-1)
    chans = []
    for i in range(4):
        ch = Image.fromarray(np.clip(pm[..., i], 0, 255).astype(np.uint8), "L")
        chans.append(np.array(ch.resize(size, Image.Resampling.LANCZOS)).astype(np.float32))
    res = np.stack(chans, axis=-1)
    ra = np.clip(res[..., 3:4], 1.0, 255.0)
    rgb = np.clip(res[..., :3] * 255.0 / ra, 0, 255)
    return np.concatenate([rgb, res[..., 3:4]], axis=-1).astype(np.uint8)


def crop_and_finish(arr: np.ndarray, max_side: int, pad: int = 2) -> tuple[Image.Image, dict]:
    """Trim to the solid alpha bbox, resize to max_side and bleed edges."""
    alpha = arr[..., 3]
    ys, xs = np.where(alpha > 16)
    x0, y0, x1, y1 = int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1
    h, w = alpha.shape
    x0 = max(0, x0 - pad); y0 = max(0, y0 - pad)
    x1 = min(w, x1 + pad); y1 = min(h, y1 + pad)
    crop = arr[y0:y1, x0:x1].copy()
    ch, cw = crop.shape[:2]
    scale = max_side / float(max(cw, ch))
    size = (max(1, round(cw * scale)), max(1, round(ch * scale)))
    resized = resize_premultiplied(crop, size)
    # Drop sub-visible alpha noise before bleeding colours.
    resized[resized[..., 3] < 3, 3] = 0
    resized[..., :3] = bleed_transparent(resized[..., :3], resized[..., 3], 16)
    info = {"size": [size[0], size[1]], "crop": [cw, ch], "source_bbox": [x0, y0, x1, y1]}
    return Image.fromarray(resized, "RGBA"), info


def idle_body_metrics() -> tuple[float, int]:
    """Mean hood-to-boots height of the idle sheet frames and its boot line."""
    sheet = np.array(Image.open(OUT / "haniko" / "idle_side.png").convert("RGBA"))
    cell_w, cell_h = 341, 485
    heights = []
    boot_line = 0
    for f in range(4):
        cell = sheet[:, f * cell_w:(f + 1) * cell_w, 3]
        ys, xs = np.where(cell > 60)
        top = int(ys.min())
        bot = int(ys.max())
        heights.append(bot - top + 1)
        boot_line = max(boot_line, bot)
    return float(np.mean(heights)), boot_line


def build_pose(arr: np.ndarray) -> tuple[Image.Image, dict]:
    """Calibrate the charge pose to the idle sheet's body size and boot line."""
    alpha = arr[..., 3]
    solid = alpha > 100
    ys, xs = np.where(solid)
    bx0, bx1, by0, by1 = int(xs.min()), int(xs.max()), int(ys.min()), int(ys.max())
    boots_bottom = by1
    low = ys > boots_bottom - 40
    boots_center = (float(xs[low].min()) + float(xs[low].max())) * 0.5
    # Hood top: topmost solid pixel in the hood columns (cape tips live outside).
    hood_cols = solid[:, 1300:1540]
    hood_top = int(np.where(hood_cols.any(axis=1))[0].min())
    body_h = float(boots_bottom - hood_top + 1)
    idle_h, _ = idle_body_metrics()
    scale = idle_h / body_h
    crop = arr[by0:by1 + 1, bx0:bx1 + 1].copy()
    ch, cw = crop.shape[:2]
    new_w = max(1, round(cw * scale))
    new_h = max(1, round(ch * scale))
    resized = resize_premultiplied(crop, (new_w, new_h))
    resized[resized[..., 3] < 3, 3] = 0
    resized[..., :3] = bleed_transparent(resized[..., :3], resized[..., 3], 14)
    cell_w, cell_h = POSE_CELL
    canvas = np.zeros((cell_h, cell_w, 4), dtype=np.uint8)
    # Boots centre on the cell vertical axis, boots bottom on the ground line.
    boots_center_resized = (boots_center - bx0) * scale
    x0 = int(round(cell_w * 0.5 - boots_center_resized))
    y0 = int(round(POSE_GROUND - new_h))
    if x0 < 0 or y0 < 0 or x0 + new_w > cell_w or y0 + new_h > cell_h:
        raise SystemExit(f"pose does not fit cell: x0={x0} y0={y0} size={new_w}x{new_h}")
    canvas[y0:y0 + new_h, x0:x0 + new_w] = resized
    info = {
        "cell": [cell_w, cell_h],
        "ground": POSE_GROUND,
        "scale_from_source": round(scale, 4),
        "idle_body_height": round(idle_h, 1),
        "source_body_height": round(body_h, 1),
        "content": [new_w, new_h],
        "offset": [x0, y0],
        "boots_center_source": round(boots_center, 1),
    }
    print(f"pose: idle_body_h={idle_h:.1f} source_body_h={body_h:.1f} scale={scale:.4f} cell={cell_w}x{cell_h} ground={POSE_GROUND} offset=({x0},{y0}) size={new_w}x{new_h}")
    return Image.fromarray(canvas, "RGBA"), info


def magenta_thumb(image: Image.Image, box: int = 420) -> Image.Image:
    thumb = image.copy()
    thumb.thumbnail((box, box), Image.Resampling.LANCZOS)
    bg = Image.new("RGBA", thumb.size, (255, 0, 255, 255))
    bg.alpha_composite(thumb)
    return bg.convert("RGB")


def main() -> None:
    RAW.mkdir(parents=True, exist_ok=True)
    (OUT / "haniko").mkdir(parents=True, exist_ok=True)
    (OUT / "vfx").mkdir(parents=True, exist_ok=True)
    SHOTS.mkdir(parents=True, exist_ok=True)
    manifest: dict = {"source": "Gemini assets supplied 2026-12-22", "assets": {}}
    review: list[tuple[str, Image.Image, str]] = []
    for name, filename in SOURCES.items():
        shutil.copyfile(SRC / filename, RAW / filename)
        arr = load_rgba(SRC / filename)
        alpha = arr[..., 3]
        clear = float((alpha == 0).mean())
        if clear < 0.30:
            raise SystemExit(f"{name}: alpha channel is not real ({clear:.1%} transparent)")
        removed = remove_exterior_white(arr, name)
        if name == "haniko_pose_carga":
            image, info = build_pose(arr)
            target = OUT / "haniko" / f"{name}.png"
            info["file"] = f"haniko/{name}.png"
        else:
            image, info = crop_and_finish(arr, VFX_MAX_SIDE[name])
            target = OUT / "vfx" / f"{name}.png"
            info["file"] = f"vfx/{name}.png"
        info["flood_filled_px"] = removed
        image.save(target, optimize=True)
        manifest["assets"][name] = info
        print(f"wrote {info['file']} {image.size}")
        review.append((name, image, f"{name}  {image.width}x{image.height}  white_removed={removed}"))

    # Review board on solid magenta: the requested transparency verification.
    cols = 3
    cell_w, cell_h = 460, 470
    rows = (len(review) + cols - 1) // cols
    board = Image.new("RGB", (cols * cell_w, rows * cell_h), (255, 0, 255))
    draw = ImageDraw.Draw(board)
    for index, (name, image, label) in enumerate(review):
        cx = (index % cols) * cell_w
        cy = (index // cols) * cell_h
        thumb = magenta_thumb(image, 400)
        board.paste(thumb, (cx + (cell_w - thumb.width) // 2, cy + 34 + (400 - thumb.height) // 2))
        draw.rectangle((cx, cy, cx + cell_w - 1, cy + 30), fill=(24, 18, 14))
        draw.text((cx + 8, cy + 8), label, fill=(255, 240, 210))
    board.save(SHOTS / "brasa_assets_review.png")
    print("wrote tools/shots/brasa_assets_review.png (magenta review)")

    (OUT / "vfx" / "manifest_especial.json").write_text(
        json.dumps(manifest, indent=2) + "\n", encoding="utf-8"
    )
    write_gdscript(manifest)
    update_index(manifest)


def write_gdscript(manifest: dict) -> None:
    pose = manifest["assets"]["haniko_pose_carga"]
    lines = [
        "# GENERATED by tools/prepare_haniko_especial.py — do not edit by hand.",
        "class_name SHBrasaData",
        "extends RefCounted",
        "",
        '## Assets of the "Lluvia de Brasas" special (2026-12-22).',
        'const POSE_CARGA := "res://assets/soulhunters/haniko/haniko_pose_carga.png"',
        f"const POSE_CELL := Vector2({pose['cell'][0]}, {pose['cell'][1]})",
        f"const POSE_GROUND := {float(pose['ground'])}",
        "",
        "const VFX := {",
    ]
    for name, info in manifest["assets"].items():
        if name == "haniko_pose_carga":
            continue
        lines.extend([
            f'\t"{name}": {{',
            f'\t\t"texture": "res://assets/soulhunters/{info["file"]}",',
            f'\t\t"size": Vector2({info["size"][0]}, {info["size"][1]}),',
            "\t},",
        ])
    lines.append("}")
    target = ROOT / "scripts" / "soulhunters" / "brasa_data.gd"
    target.write_text("\n".join(lines) + "\n", encoding="utf-8")
    print(f"wrote {target.relative_to(ROOT).as_posix()}")


def update_index(manifest: dict) -> None:
    path = OUT / "index.json"
    index = json.loads(path.read_text(encoding="utf-8")) if path.exists() else {"generated_with": "", "assets": []}
    assets: list[str] = index.get("assets", [])
    for info in manifest["assets"].values():
        rel = info["file"]
        if rel not in assets:
            assets.append(rel)
    index["assets"] = assets
    path.write_text(json.dumps(index, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print(f"updated index.json ({len(assets)} assets)")


if __name__ == "__main__":
    main()
