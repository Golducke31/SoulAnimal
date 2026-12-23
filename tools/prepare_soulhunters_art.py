#!/usr/bin/env python3
"""Prepare the generated SoulAnimals art into runtime-ready Godot assets.

The generator writes files with prompt-derived names into art-source/raw.
This script converts them to stable, code-facing keys under assets/soulhunters,
removes paper backgrounds, crops to the subject, and writes an index manifest.
"""

from __future__ import annotations

import json
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[1]
RAW = ROOT / "art-source" / "raw"
OUT = ROOT / "assets" / "soulhunters"
SHOTS = ROOT / "tools" / "shots"

RAW_MAP = {
    "kael": "Keep_the_EXACT_rendering_style_2026-12-17T08-11-34.png",
    "forest": "Keep_the_EXACT_rendering_style_2026-12-17T08-11-55.png",
    "ixchel": "Keep_the_EXACT_rendering_style_2026-12-17T08-12-58.png",
    "brom": "Keep_the_EXACT_rendering_style_2026-12-17T08-13-25.png",
    "mossi": "Keep_the_EXACT_rendering_style_2026-12-17T08-15-29.png",
    "wolf": "Keep_the_EXACT_rendering_style_2026-12-17T08-15-54.png",
    "ruins": "Keep_the_EXACT_rendering_style_2026-12-17T08-16-16.png",
    "icons": "Keep_the_EXACT_rendering_style_2026-12-17T08-16-36.png",
    "brasa": "Keep_the_EXACT_rendering_style_2026-12-17T08-17-24.png",
    "nilo": "Keep_the_EXACT_rendering_style_2026-12-17T08-17-47.png",
    "neri": "Keep_the_EXACT_rendering_style_2026-12-17T08-41-18.png",
    "neri_poses": "Keep_the_EXACT_rendering_style_2026-12-17T08-42-48.png",
    "neri_sabre_sheet": "Keep_the_EXACT_rendering_style_2026-12-17T09-23-45.png",
    "neri_staff_sheet": "Keep_the_EXACT_rendering_style_2026-12-17T09-26-55.png",
    "neri_maul_sheet": "Keep_the_EXACT_rendering_style_2026-12-17T09-28-34.png",
    "neri_walk_directions": "Keep_the_EXACT_rendering_style_2026-12-17T13-29-32.png",
    "neri_walk_left_fix": "Keep_the_EXACT_rendering_style_2026-12-17T13-30-56.png",
    "haniko": "haniko_base.png",
    "haniko_base": "haniko_base.png",
    "props_forest": "props_forest.png",
    "terrain_forest_glade": "terrain_forest_glade.jpg",
    "forest_glade": "terrain_forest_glade.jpg",
}

SPRITES = {
    "kael": ("characters/kael.png", 320),
    "ixchel": ("characters/ixchel.png", 320),
    "brom": ("characters/brom.png", 320),
    "mossi": ("soulanimals/mossi.png", 256),
    "brasa": ("soulanimals/brasa.png", 256),
    "nilo": ("soulanimals/nilo.png", 256),
    "wolf": ("enemies/bramble_wolf.png", 256),
    "haniko": ("characters/haniko.png", 320),
}

BACKDROPS = {
    "forest": "environment/forest_clearing.png",
    "forest_glade": "environment/forest_glade.png",
    "ruins": "environment/ruins_gate.png",
}

PROP_CROPS = {
    "mossy_rock": "props/mossy_rock.png",
    "stump": "props/stump.png",
    "glowing_ferns": "props/glowing_ferns.png",
    "bush": "props/bush.png",
}

ICON_CROPS = {
    "sabre": "icons/weapon_sabre.png",
    "staff": "icons/weapon_staff.png",
    "maul": "icons/weapon_maul.png",
    "amulet": "icons/equipment_amulet.png",
}

NERI_POSE_CROPS = {
    "run": "characters/neri_run.png",
    "attack": "characters/neri_attack.png",
    "cast": "characters/neri_cast.png",
    "hurt": "characters/neri_hurt.png",
}

WEAPON_POSE_NAMES = ["idle", "walk_a", "walk_b", "windup", "impact", "hurt"]
WEAPON_POSE_SHEETS = {
    "sabre": "neri_sabre_sheet",
    "staff": "neri_staff_sheet",
    "maul": "neri_maul_sheet",
}

WALK_DIRECTIONS = ["down", "left", "right", "up"]
WALK_FRAMES = 4


def _paper_pixels(image: Image.Image, benchmark: tuple[int, int, int] | None = None) -> None:
    """Zero out bright low-saturation pixels, or pixels near a sampled backdrop colour.

    Some generator outputs bake a grey/white checkerboard into the RGB channels.
    A border flood-fill alone cannot reach the isolated grey squares, so the
    neutral backdrop has to be removed globally while keeping saturated art.
    """
    px = image.load()
    w, h = image.size
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if not a:
                continue
            if benchmark is not None:
                distance = max(abs(r - benchmark[0]), abs(g - benchmark[1]), abs(b - benchmark[2]))
                if distance < 34:
                    px[x, y] = (255, 255, 255, 0)
                    continue
            if min(r, g, b) > 208 and (max(r, g, b) - min(r, g, b)) < 15:
                px[x, y] = (255, 255, 255, 0)


def cutout(
    source: Image.Image,
    threshold: int = 30,
    sample_border: bool = False,
) -> Image.Image:
    image = source.convert("RGBA")
    benchmark = image.getpixel((0, 0))[:3] if sample_border else None
    _paper_pixels(image, benchmark)
    # Flood from the border and from points along the border: paper texture can
    # break the connectivity of a single corner flood-fill.
    w, h = image.size
    points = []
    for x in range(0, w, max(1, w // 24)):
        points.extend(((x, 0), (x, h - 1)))
    for y in range(0, h, max(1, h // 24)):
        points.extend(((0, y), (w - 1, y)))
    points.extend(((0, 0), (w - 1, 0), (0, h - 1), (w - 1, h - 1)))
    for point in points:
        if point[0] < w and point[1] < h:
            ImageDraw.floodfill(image, point, (255, 255, 255, 0), thresh=threshold)
    alpha = image.getchannel("A").filter(ImageFilter.GaussianBlur(0.55))
    alpha = alpha.point(lambda value: 0 if value < 45 else value)
    image.putalpha(alpha)
    image = remove_specks(image)
    bbox = image.getbbox()
    if bbox:
        image = image.crop(bbox)
    return image


def remove_specks(image: Image.Image, min_area: int = 16) -> Image.Image:
    """Drop tiny isolated alpha islands left by generator checkerboards."""
    from collections import deque

    alpha = image.getchannel("A")
    pixels = alpha.load()
    w, h = alpha.size
    visited = bytearray(w * h)
    for y in range(h):
        for x in range(w):
            index = y * w + x
            if visited[index] or pixels[x, y] < 128:
                continue
            queue = deque([(x, y)])
            visited[index] = 1
            component = []
            while queue:
                cx, cy = queue.popleft()
                component.append((cx, cy))
                for nx, ny in ((cx - 1, cy), (cx + 1, cy), (cx, cy - 1), (cx, cy + 1)):
                    if 0 <= nx < w and 0 <= ny < h:
                        ni = ny * w + nx
                        if not visited[ni] and pixels[nx, ny] >= 128:
                            visited[ni] = 1
                            queue.append((nx, ny))
            if len(component) < min_area:
                for cx, cy in component:
                    pixels[cx, cy] = 0
    image.putalpha(alpha)
    return image


def contain(image: Image.Image, size: int, pad: int = 10) -> Image.Image:
    image = image.copy()
    image.thumbnail((size - pad * 2, size - pad * 2), Image.Resampling.LANCZOS)
    canvas = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    canvas.alpha_composite(image, ((size - image.width) // 2, (size - image.height) // 2))
    return canvas


def save(image: Image.Image, relative: str) -> None:
    target = OUT / relative
    target.parent.mkdir(parents=True, exist_ok=True)
    image.save(target, optimize=True)
    print(f"wrote {relative} {image.size}")


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    SHOTS.mkdir(parents=True, exist_ok=True)
    manifest = {"generated_with": "imagegen image-to-image", "assets": []}

    for key, (relative, size) in SPRITES.items():
        image = cutout(Image.open(RAW / RAW_MAP[key]))
        save(contain(image, size), relative)
        manifest["assets"].append(relative.replace("\\", "/"))

    for key, relative in BACKDROPS.items():
        image = Image.open(RAW / RAW_MAP[key]).convert("RGB")
        if key == "forest_glade":
            image = image.resize((1536, 864), Image.LANCZOS)
        save(image, relative)
        manifest["assets"].append(relative.replace("\\", "/"))

    sheet = Image.open(RAW / RAW_MAP["icons"]).convert("RGBA")
    w, h = sheet.size
    quadrants = {
        "sabre": (0, 0, w // 2, h // 2),
        "staff": (w // 2, 0, w, h // 2),
        "maul": (0, h // 2, w // 2, h),
        "amulet": (w // 2, h // 2, w, h),
    }
    for key, relative in ICON_CROPS.items():
        image = cutout(sheet.crop(quadrants[key]), threshold=36, sample_border=True)
        save(contain(image, 128, 6), relative)
        manifest["assets"].append(relative.replace("\\", "/"))

    props_sheet = Image.open(RAW / RAW_MAP["props_forest"]).convert("RGBA")
    props_w, props_h = props_sheet.size
    prop_quadrants = {
        "mossy_rock": (0, 0, props_w // 2, props_h // 2),
        "stump": (props_w // 2, 0, props_w, props_h // 2),
        "glowing_ferns": (0, props_h // 2, props_w // 2, props_h),
        "bush": (props_w // 2, props_h // 2, props_w, props_h),
    }
    for key, relative in PROP_CROPS.items():
        image = cutout(props_sheet.crop(prop_quadrants[key]), threshold=36, sample_border=True)
        save(contain(image, 256, 8), relative)
        manifest["assets"].append(relative.replace("\\", "/"))

    pose_sheet = Image.open(RAW / RAW_MAP["neri_poses"]).convert("RGBA")
    pw, ph = pose_sheet.size
    pose_quadrants = {
        "run": (0, 0, pw // 2, ph // 2),
        "attack": (pw // 2, 0, pw, ph // 2),
        "cast": (0, ph // 2, pw // 2, ph),
        "hurt": (pw // 2, ph // 2, pw, ph),
    }
    for key, relative in NERI_POSE_CROPS.items():
        image = cutout(pose_sheet.crop(pose_quadrants[key]), threshold=36, sample_border=True)
        save(contain(image, 320, 8), relative)
        manifest["assets"].append(relative.replace("\\", "/"))

    # One six-pose sheet per weapon: only that weapon is present in every cell.
    for weapon_id, raw_key in WEAPON_POSE_SHEETS.items():
        weapon_sheet = Image.open(RAW / RAW_MAP[raw_key]).convert("RGBA")
        sheet_w, sheet_h = weapon_sheet.size
        cell_w, cell_h = sheet_w // 3, sheet_h // 2
        for index, pose_name in enumerate(WEAPON_POSE_NAMES):
            column = index % 3
            row = index // 3
            box = (
                column * cell_w,
                row * cell_h,
                (column + 1) * cell_w,
                (row + 1) * cell_h,
            )
            image = cutout(weapon_sheet.crop(box), threshold=36, sample_border=True)
            relative = f"characters/neri_{weapon_id}_{pose_name}.png"
            save(contain(image, 320, 8), relative)
            manifest["assets"].append(relative.replace("\\", "/"))

    # Four-direction walk sheet: rows are down / left / right / up, columns are frames.
    walk_sheet = Image.open(RAW / RAW_MAP["neri_walk_directions"]).convert("RGBA")
    walk_w, walk_h = walk_sheet.size
    cell_w, cell_h = walk_w // WALK_FRAMES, walk_h // len(WALK_DIRECTIONS)
    for row, direction in enumerate(WALK_DIRECTIONS):
        for frame in range(WALK_FRAMES):
            box = (
                frame * cell_w,
                row * cell_h,
                (frame + 1) * cell_w,
                (row + 1) * cell_h,
            )
            image = cutout(walk_sheet.crop(box), threshold=36, sample_border=True)
            relative = f"characters/neri_walk_{direction}_{frame}.png"
            save(contain(image, 320, 8), relative)
            manifest["assets"].append(relative.replace("\\", "/"))

    # The generated sheet flipped two left-facing frames; replace that row with
    # a dedicated, corrected left-only strip.
    left_strip = Image.open(RAW / RAW_MAP["neri_walk_left_fix"]).convert("RGBA")
    strip_w, strip_h = left_strip.size
    strip_cell_w = strip_w // WALK_FRAMES
    for frame in range(WALK_FRAMES):
        box = (frame * strip_cell_w, 0, (frame + 1) * strip_cell_w, strip_h)
        image = cutout(left_strip.crop(box), threshold=36, sample_border=True)
        save(contain(image, 320, 8), f"characters/neri_walk_left_{frame}.png")

    (OUT / "index.json").write_text(
        json.dumps(manifest, indent=2, ensure_ascii=False) + "\n", encoding="utf-8"
    )

    # Review artefact: intentionally outside assets/ so it is not bundled.
    review_keys = (
        list(SPRITES)
        + ["icons"]
        + list(BACKDROPS)
        + ["neri_poses"]
        + ["sheet_" + weapon_id for weapon_id in WEAPON_POSE_SHEETS]
        + ["walk_directions"]
    )
    tile_w, tile_h = 220, 190
    rows = (len(review_keys) + 4) // 5
    board = Image.new("RGB", (tile_w * 5, tile_h * rows), "#202422")
    draw = ImageDraw.Draw(board)
    for i, key in enumerate(review_keys):
        if key in BACKDROPS:
            image = Image.open(OUT / BACKDROPS[key]).convert("RGB")
        elif key == "icons":
            image = Image.new("RGB", (128, 128), "#e8dcc0")
            for j, rel in enumerate(ICON_CROPS.values()):
                icon = Image.open(OUT / rel).convert("RGBA")
                icon.thumbnail((56, 56))
                image.paste(icon, ((j % 2) * 64, (j // 2) * 64), icon)
        elif key == "neri_poses":
            image = Image.new("RGB", (160, 160), "#34443c")
            for j, rel in enumerate(NERI_POSE_CROPS.values()):
                pose = Image.open(OUT / rel).convert("RGBA")
                pose.thumbnail((74, 74))
                image.paste(pose, ((j % 2) * 80, (j // 2) * 80), pose)
        elif key == "walk_directions":
            image = Image.new("RGB", (180, 152), "#34443c")
            for j, direction in enumerate(WALK_DIRECTIONS):
                for frame in range(WALK_FRAMES):
                    rel = f"characters/neri_walk_{direction}_{frame}.png"
                    pose = Image.open(OUT / rel).convert("RGBA")
                    pose.thumbnail((40, 34))
                    image.paste(pose, (frame * 45, j * 38), pose)
        elif key.startswith("sheet_"):
            weapon_id = key.replace("sheet_", "", 1)
            image = Image.new("RGB", (180, 120), "#34443c")
            for j, pose_name in enumerate(WEAPON_POSE_NAMES):
                rel = f"characters/neri_{weapon_id}_{pose_name}.png"
                pose = Image.open(OUT / rel).convert("RGBA")
                pose.thumbnail((54, 54))
                image.paste(pose, ((j % 3) * 60, (j // 3) * 60), pose)
        else:
            rel, _ = SPRITES[key]
            image = Image.new("RGB", (128, 128), "#34443c")
            sprite = Image.open(OUT / rel).convert("RGBA")
            sprite.thumbnail((118, 118))
            image.paste(sprite, ((128 - sprite.width) // 2, (128 - sprite.height) // 2), sprite)
        image.thumbnail((200, 155))
        x = (i % 5) * tile_w + (tile_w - image.width) // 2
        y = (i // 5) * tile_h + 8
        board.paste(image, (x, y))
        draw.text(((i % 5) * tile_w + 8, (i // 5) * tile_h + 166), key, fill="#f4ead0")
    board.save(SHOTS / "soulhunters_art_review.png")
    print("wrote index.json and review sheet")


if __name__ == "__main__":
    main()
