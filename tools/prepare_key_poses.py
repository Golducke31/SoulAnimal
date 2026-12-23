#!/usr/bin/env python3
"""Import the 5 key poses (2026-12-22) into the Godot project.

Sources (C:/Users/emanu/Desktop, copied to art-source/raw/key_poses):
  - Gemini_Generated_Image_3b102bbf21a6eac2.png -> haniko_salto_subida.png
  - promo.png                                    -> haniko_salto_caida.png
  - Gemini_Generated_Image_68828f310789567a.png  -> haniko_picada.png
  - asd.png                                      -> haniko_lanzamiento_especial.png
  - Gemini_Generated_Image_ee14212df679617b.png  -> pose_muerte.png (ciervo guardián)

Transparency: border-contiguous flood fill ONLY (never a global white delete),
soft tolerance for antialiasing, trimmed to solid alpha bbox with a small
symmetric margin, colour bled into transparent pixels and premultiplied-alpha
LANCZOS resize so no dark/halo fringes appear around the ink outlines.

Calibration:
  - Haniko: normalize the torso-band height to the idle sheet's real body
    height (~421.75 px in cell space) so the character never grows or shrinks
    across states. All four share one cell (860x640) and sprite_scale 0.34.
      * lanzamiento_especial = ground pose: both boot soles on ground=612.
      * subida / caida / picada = aerial poses: aligned by torso centre to a
        shared virtual ground (548) so switching ascending <-> descending <-> dive
        never jumps; leading fist of picada lands front/low in the dive hitbox.
  - Ciervo: normalize fur width to the standing idle pose's fur width so body,
    stone saddle and antlers keep their proportions; the lowest opaque pixels
    (belly, folded legs, scarf ends) sit on the same ground row (331) as the
    standing hooves.

Outputs: runtime PNGs, scripts/soulhunters/key_pose_data.gd (SHKeyPoseData),
assets/soulhunters/haniko/key_poses.json, index.json update, and a magenta
review board tools/shots/key_poses_review.png.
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
RAW = ROOT / "art-source" / "raw" / "key_poses"
OUT = ROOT / "assets" / "soulhunters"
SHOTS = ROOT / "tools" / "shots"

SOURCES = {
    "haniko_salto_subida": "Gemini_Generated_Image_3b102bbf21a6eac2.png",
    "haniko_salto_caida": "promo.png",
    "haniko_picada": "Gemini_Generated_Image_68828f310789567a.png",
    "haniko_lanzamiento_especial": "asd.png",
    "pose_muerte": "Gemini_Generated_Image_ee14212df679617b.png",
}

WHITE_MIN = 232
WHITE_CHROMA = 28

# Haniko shared cell + sprite_scale (identical to the existing sheet system).
KEY_CELL = (860, 640)
KEY_GROUND = KEY_CELL[1] - 28      # 612, boot line for the ground pose
AERIAL_GROUND = 548.0              # virtual ground -> torso anchor at actor_y=-50
KEY_CENTER_X = KEY_CELL[0] * 0.5   # 430

# Source landmarks (measured on the 2688x1512 originals).
#   belt: waist/torso centre used for alignment
#   boots_y: sole row for the ground pose (mean of both boots)
#   hand: the fist that holds the knife (weapon_visible=false hides it)
HANIKO_SPEC = {
    "haniko_salto_subida": {
        "face": (1517, 450), "band_h": 1009,
        "belt": (1450, 810), "kind": "aerial",
        "hand": (1880, 332), "weapon_angle": -0.55, "weapon_visible": True,
    },
    "haniko_salto_caida": {
        "face": (1431, 603), "band_h": 1000,
        "belt": (1360, 860), "kind": "aerial",
        "hand": (1712, 847), "weapon_angle": 0.0, "weapon_visible": False,
    },
    "haniko_picada": {
        "face": (1666, 625), "band_h": 917,
        "belt": (1430, 780), "kind": "aerial",
        "hand": (2022, 1015), "weapon_angle": 0.85, "weapon_visible": True,
    },
    "haniko_lanzamiento_especial": {
        "face": (1493, 519), "band_h": 1057,
        "belt": (1400, 850), "boots_y": 1354.0, "kind": "ground",
        "hand": (1963, 675), "weapon_angle": 0.10, "weapon_visible": False,
    },
}

# Ciervo canvas convention (matches the four standing poses).
DEER_CONTENT_H = 331
DEER_CANVAS_H = 333
DEER_PAD = 20


def load_rgba(path: Path) -> np.ndarray:
    return np.array(Image.open(path).convert("RGBA")).astype(np.uint8)


def remove_exterior_white(arr: np.ndarray, label: str) -> int:
    """Flood fill contiguous near-white pixels from the outer border only."""
    rgb = arr[..., :3].astype(np.int16)
    alpha = arr[..., 3]
    lo = rgb.min(axis=2)
    hi = rgb.max(axis=2)
    candidate = (alpha > 0) & (lo >= WHITE_MIN) & ((hi - lo) <= WHITE_CHROMA)
    if not candidate.any():
        print(f"flood-fill {label}: 0 px (alfa real, sin fondo blanco)")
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


def idle_body_height() -> float:
    sheet = load_rgba(OUT / "haniko" / "idle_side.png")
    cw, ch = 341, 485
    heights = []
    for f in range(4):
        ys, _ = np.where(sheet[:, f * cw:(f + 1) * cw, 3] > 90)
        heights.append(int(ys.max()) - int(ys.min()) + 1)
    return float(np.mean(heights))


def idle_fur_width() -> int:
    arr = load_rgba(OUT / "boss" / "unified" / "ciervo_completo.png")
    r, g, b, a = [arr[..., i].astype(int) for i in range(4)]
    fur = (a > 100) & (r > 95) & (r > g * 1.25) & (g > b * 1.05) & (b < 110)
    ys, xs = np.where(fur)
    return int(xs.max() - xs.min() + 1)


def source_fur_width(arr: np.ndarray) -> int:
    r, g, b, a = [arr[..., i].astype(int) for i in range(4)]
    fur = (a > 100) & (r > 95) & (r > g * 1.25) & (g > b * 1.05) & (b < 110)
    ys, xs = np.where(fur)
    return int(xs.max() - xs.min() + 1)


def finish(arr: np.ndarray) -> np.ndarray:
    arr[arr[..., 3] < 3, 3] = 0
    arr[..., :3] = bleed_transparent(arr[..., :3], arr[..., 3], 14)
    return arr


def build_haniko(name: str, arr: np.ndarray, idle_h: float) -> tuple[Image.Image, dict]:
    spec = HANIKO_SPEC[name]
    alpha = arr[..., 3]
    ys, xs = np.where(alpha > 16)
    bx0, by0, bx1, by1 = int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1
    crop = arr[by0:by1, bx0:bx1].copy()
    scale = idle_h / float(spec["band_h"])
    ch, cw = crop.shape[:2]
    new_w, new_h = max(1, round(cw * scale)), max(1, round(ch * scale))
    resized = finish(resize_premultiplied(crop, (new_w, new_h)))

    belt_x, belt_y = spec["belt"]
    content_x = (belt_x - bx0) * scale
    content_y = (belt_y - by0) * scale
    x0 = int(round(KEY_CENTER_X - content_x))
    if spec["kind"] == "ground":
        # Both boot soles on the same ground line as idle/run.
        ground = float(KEY_GROUND)
        y0 = int(round(ground - (spec["boots_y"] - by0) * scale))
    else:
        # Torso centre aligned across subida/caida/picada (no vertical jump).
        ground = AERIAL_GROUND
        r_torso = 330.0
        y0 = int(round(r_torso - content_y))
    cell_w, cell_h = KEY_CELL
    if x0 < 0 or y0 < 0 or x0 + new_w > cell_w or y0 + new_h > cell_h:
        raise SystemExit(f"{name}: does not fit cell x0={x0} y0={y0} size={new_w}x{new_h}")
    canvas = np.zeros((cell_h, cell_w, 4), dtype=np.uint8)
    canvas[y0:y0 + new_h, x0:x0 + new_w] = resized

    hand_x, hand_y = spec["hand"]
    hand_cell = [
        round(x0 + (hand_x - bx0) * scale, 1),
        round(y0 + (hand_y - by0) * scale, 1),
    ]
    info = {
        "texture": f"haniko/{name}.png",
        "cell": list(KEY_CELL),
        "ground": ground,
        "hand": hand_cell,
        "weapon_angle": spec["weapon_angle"],
        "weapon_visible": spec["weapon_visible"],
        "scale_from_source": round(scale, 4),
        "idle_body_height": round(idle_h, 1),
        "source_band_height": spec["band_h"],
        "content": [new_w, new_h],
        "offset": [x0, y0],
        "source_bbox": [bx0, by0, bx1, by1],
        "anchor": spec["kind"],
        "flood_filled_px": 0,
    }
    print(f"{name}: scale={scale:.4f} cell={KEY_CELL} ground={ground} "
          f"offset=({x0},{y0}) size={new_w}x{new_h} hand={hand_cell}")
    return Image.fromarray(canvas, "RGBA"), info


def build_muerte(arr: np.ndarray, idle_fur: int) -> tuple[Image.Image, dict]:
    alpha = arr[..., 3]
    ys, xs = np.where(alpha > 16)
    bx0, by0, bx1, by1 = int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1
    crop = arr[by0:by1, bx0:bx1].copy()
    # Fur width is foreshortened ~20% when the deer lies down, so match the
    # standing body by scaling fur width up by 1.20 (verified against the stone
    # saddle and antler spread on the review board).
    src_fur = source_fur_width(arr)
    scale = (idle_fur / float(src_fur)) * 1.20
    ch, cw = crop.shape[:2]
    new_w, new_h = max(1, round(cw * scale)), max(1, round(ch * scale))
    resized = finish(resize_premultiplied(crop, (new_w, new_h)))

    # Align lowest opaque pixels (belly / folded legs / scarf tips) to ground 331.
    ground = DEER_CONTENT_H
    canvas_w = max(296, new_w + 2 * DEER_PAD)
    x0 = int(round(canvas_w * 0.5 - new_w * 0.5))
    y0 = ground - new_h
    canvas = np.zeros((DEER_CANVAS_H, canvas_w, 4), dtype=np.uint8)
    canvas[y0:y0 + new_h, x0:x0 + new_w] = resized
    # Origin is the pixel that maps to (0,0) under cuerpo_completo.position=-origin.
    # Centre the lying body horizontally on the same axis as the standing deer.
    origin = (canvas_w * 0.5, float(ground))
    info = {
        "texture": "boss/unified/pose_muerte.png",
        "canvas": [canvas_w, DEER_CANVAS_H],
        "origin": list(origin),
        "ground": ground,
        "body_scale": 1.00,
        "anillo_pos": [0, -295],
        "anillo_scale": 0.95,
        "anim_vivo": 0.0,
        "scale_from_source": round(scale, 5),
        "idle_fur_width": idle_fur,
        "source_fur_width": src_fur,
        "content": [new_w, new_h],
        "offset": [x0, y0],
        "source_bbox": [bx0, by0, bx1, by1],
        "flood_filled_px": 0,
    }
    print(f"pose_muerte: fur idle={idle_fur} src={src_fur} scale={scale:.5f} "
          f"offset=({x0},{y0}) size={new_w}x{new_h} origin={origin}")
    return Image.fromarray(canvas, "RGBA"), info


def magenta_thumb(image: Image.Image, box: int = 420) -> Image.Image:
    thumb = image.copy()
    thumb.thumbnail((box, box), Image.Resampling.LANCZOS)
    bg = Image.new("RGBA", thumb.size, (255, 0, 255, 255))
    bg.alpha_composite(thumb)
    return bg.convert("RGB")


def write_gdscript(manifest: dict) -> None:
    lines = [
        "# GENERATED by tools/prepare_key_poses.py — do not edit by hand.",
        "class_name SHKeyPoseData",
        "extends RefCounted",
        "",
        "## Five key poses (2026-12-22): four Haniko states + the Guardian's death pose.",
        "const ART := \"res://assets/soulhunters/\"",
        "const POSES := {",
    ]
    for name, info in manifest["haniko"].items():
        lines.extend([
            f'\t"{name}": {{',
            f'\t\t"texture": ART + "{info["texture"]}",',
            f'\t\t"cell": Vector2({info["cell"][0]}, {info["cell"][1]}),',
            f'\t\t"ground": {float(info["ground"])},',
            f'\t\t"hand": Vector2({info["hand"][0]}, {info["hand"][1]}),',
            f'\t\t"weapon_angle": {info["weapon_angle"]},',
            f'\t\t"weapon_visible": {"true" if info["weapon_visible"] else "false"},',
            "\t},",
        ])
    lines.append("}")
    m = manifest["boss"]
    lines.extend([
        "const BOSS_MUERTE := {",
        f'\t"texture": ART + "{m["texture"]}",',
        f'\t"origin": Vector2({float(m["origin"][0])}, {float(m["origin"][1])}),',
        f'\t"body_scale": {float(m["body_scale"])},',
        f'\t"anillo_pos": Vector2({float(m["anillo_pos"][0])}, {float(m["anillo_pos"][1])}),',
        f'\t"anillo_scale": {float(m["anillo_scale"])},',
        f'\t"anim_vivo": {float(m["anim_vivo"])},',
        "}",
    ])
    target = ROOT / "scripts" / "soulhunters" / "key_pose_data.gd"
    target.write_text("\n".join(lines) + "\n", encoding="utf-8")
    print(f"wrote {target.relative_to(ROOT).as_posix()}")


def update_index(manifest: dict) -> None:
    path = OUT / "index.json"
    index = json.loads(path.read_text(encoding="utf-8")) if path.exists() else {"generated_with": "", "assets": []}
    assets: list[str] = index.get("assets", [])
    for info in list(manifest["haniko"].values()) + [manifest["boss"]]:
        rel = info["texture"]
        if rel not in assets:
            assets.append(rel)
    index["assets"] = assets
    path.write_text(json.dumps(index, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print(f"updated index.json ({len(assets)} assets)")


def main() -> None:
    RAW.mkdir(parents=True, exist_ok=True)
    (OUT / "haniko").mkdir(parents=True, exist_ok=True)
    (OUT / "boss" / "unified").mkdir(parents=True, exist_ok=True)
    SHOTS.mkdir(parents=True, exist_ok=True)
    idle_h = idle_body_height()
    idle_fur = idle_fur_width()
    manifest: dict = {"source": "Gemini assets supplied 2026-12-22", "haniko": {}, "boss": {}}
    review: list[tuple[str, Image.Image, str]] = []
    for name, filename in SOURCES.items():
        shutil.copyfile(SRC / filename, RAW / filename)
        arr = load_rgba(SRC / filename)
        clear = float((arr[..., 3] == 0).mean())
        if clear < 0.30:
            raise SystemExit(f"{name}: alpha channel is not real ({clear:.1%} transparent)")
        removed = remove_exterior_white(arr, name)
        if name == "pose_muerte":
            image, info = build_muerte(arr, idle_fur)
            target = OUT / "boss" / "unified" / "pose_muerte.png"
            manifest["boss"] = info
        else:
            image, info = build_haniko(name, arr, idle_h)
            target = OUT / "haniko" / f"{name}.png"
            manifest["haniko"][name] = info
        info["flood_filled_px"] = removed
        image.save(target, optimize=True)
        print(f"wrote {info['texture']} {image.size}")
        review.append((name, image, f"{name}  {image.width}x{image.height}  white_removed={removed}"))

    # Magenta review board for transparency verification.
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
    board.save(SHOTS / "key_poses_review.png")
    print("wrote tools/shots/key_poses_review.png (magenta review)")

    (OUT / "haniko" / "key_poses.json").write_text(
        json.dumps(manifest, indent=2, ensure_ascii=False) + "\n", encoding="utf-8"
    )
    write_gdscript(manifest)
    update_index(manifest)


if __name__ == "__main__":
    main()
