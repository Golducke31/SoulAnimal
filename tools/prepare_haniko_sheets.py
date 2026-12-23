#!/usr/bin/env python3
"""Cut the Haniko pixel-art sheets and weapon packs into runtime-ready strips.

Source sheets live in art-source/raw/haniko (Gemini output, ~2688px wide, real
alpha but no reliable grid). This script:

1. verifies every PNG has a real alpha channel (not a baked checkerboard),
2. halves the resolution with an area filter (the art blocks are ~6px wide, so
   no pixel grid is destroyed and textures stay small),
3. finds each frame by its alpha silhouette instead of trusting equal columns,
4. repacks every animation into ONE horizontal strip of equal-width cells with
   the boots on a shared ground line and the hood on the cell's x-axis,
5. records the right-hand fist position per frame (WeaponPivot anchor),
6. crops each weapon tightly, pointing right with a free grip on the left.

Outputs: assets/soulhunters/haniko/*.png, assets/soulhunters/weapons/*.png,
assets/soulhunters/haniko/manifest.json and a review sheet in tools/shots/.
"""

from __future__ import annotations

import json
from collections import deque
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1]
RAW = ROOT / "art-source" / "raw" / "haniko"
RAW2 = ROOT / "art-source" / "raw" / "hanikodos"
OUT = ROOT / "assets" / "soulhunters"
SHOTS = ROOT / "tools" / "shots"

REDUCE = 2
ALPHA_SOLID = 60
# Transparent margin on every side of each cell. The review sheet draws a
# divider at cell boundaries, so the sprite must never reach that line (and
# an AtlasTexture cell must never clip the cape or the extended fist).
PAD = 28

# name -> (source file, frame count, alignment, fps, loop)
SHEETS = {
    "idle_side": ("haniko_idle_side.png", 4, "ground", 6.0, True),
    "walk_side": ("hanikodos/walk_side.png", 4, "ground", 9.0, True),
    "walk_up": ("haniko_walk_up.png", 4, "ground", 9.0, True),
    "walk_down": ("haniko_walk_down.png", 4, "ground", 9.0, True),
    "run_side": ("hanikodos/run_side.png", 4, "ground", 14.0, True),
    "attack_side": ("hanikodos/attack_side.png", 5, "ground", 15.0, False),
    "combo2_side": ("hanikodos/combo2_side.png", 4, "ground", 12.0, False),
    "combo3_side": ("hanikodos/combo3_side.png", 4, "ground", 11.0, False),
    "jump_side": ("haniko_jump_side.png", 4, "air", 12.0, False),
    "react_side": ("hanikodos/react_side.png", 4, "ground", 10.0, False),
}

# Right-fist position per frame in FINAL CELL PIXELS (x, y), read by hand from
# gridded previews of the packed strips. The generator draws the right fist
# with bare skin; each value is the centre of the largest skin blob that is
# not the face. These are the WeaponPivot anchors: the weapon grip is pinned
# exactly here. For the front/back walk sheets the right hand is the one on
# screen-left (the character faces the camera).
# Anchors are offsets from the CELL CENTRE, so changing PAD never shifts the
# weapon off the fist. Combo 2 uses the FAR (left) hand on frames 2-3.
HAND_ANCHORS: dict[str, dict[int, tuple[float, float]]] = {
    "idle_side": {0: (81.5, 56.5), 1: (86.5, 51.5), 2: (87.5, 49.5), 3: (83.5, 56.5)},
    "walk_side": {0: (60.0, 3.5), 1: (58.0, -4.5), 2: (24.0, 32.5), 3: (52.0, 2.5)},
    "walk_up": {0: (-96.5, 68.0), 1: (-98.5, 70.0), 2: (-98.5, 68.0), 3: (-81.5, 61.0)},
    "walk_down": {0: (-96.5, 67.0), 1: (-98.5, 71.0), 2: (-92.5, 63.0), 3: (-86.5, 63.0)},
    "run_side": {0: (114.5, -61.0), 1: (90.5, 8.0), 2: (77.5, -15.0), 3: (106.5, -57.0)},
    "attack_side": {0: (-83.0, -128.0), 1: (-102.0, -52.0), 2: (212.0, -68.0), 3: (120.0, 72.0), 4: (137.0, -64.0)},
    "combo2_side": {0: (68.0, 81.5), 1: (136.0, -164.5), 2: (102.0, -180.5), 3: (60.0, 4.5)},
    "combo3_side": {0: (22.0, -15.5), 1: (193.0, -22.5), 2: (209.0, -54.5), 3: (76.0, -38.5)},
    "jump_side": {0: (69.5, 73.0), 1: (124.5, -51.0), 2: (112.5, -12.0), 3: (138.5, 22.0)},
    "react_side": {0: (81.0, -13.5), 1: (63.0, 52.5), 2: (112.0, -56.5), 3: (102.0, 81.5)},
}

# Grip point inside each cropped weapon texture (texture pixels from top-left).
# knife/blade/axe: centre of leather wrap; spear: wrapped shaft; claw: empty
# wrist opening. The sprite is offset by -grip so the pivot sits on the hand.
GRIP_OFFSETS: dict[str, tuple[float, float]] = {
    "iron_knife": (50, 32),
    "bone_blade": (55, 45),
    "spirit_fang": (50, 40),
    "hunting_knife": (52, 45),
    "short_sword": (50, 55),
    "hunting_spear": (120, 36),
    "light_axe": (90, 78),
    "claw_gauntlet": (40, 55),
}

# The generator drew some sheets at a slightly different body scale. These
# factors were tuned by comparing hood width, hood area and face size against
# the idle sheet (the run strip came out ~15% smaller, the attack strip ~8%).
# The second generation drew Haniko slightly taller than the idle reference.
# Normalise by silhouette height so the boots and body keep the same on-screen
# size across idle/walk/run/combo/reaction sheets.
SHEET_SCALE = {
    "walk_side": 0.86,
    "run_side": 0.90,
    "attack_side": 0.94,
    "combo2_side": 0.87,
    "combo3_side": 0.96,
    "react_side": 0.90,
}

# Only the first three knives stay in the game. The other pack is retired.
WEAPON_PACKS = {
    "hanikodos/weapons_short_v2.png": ["iron_knife", "bone_blade", "spirit_fang"],
}

# The generator filled the four quadrants of a 16:9 canvas, so each knife came
# out almost as long as Haniko's torso. Scale to ~40% of body height with
# nearest-neighbour resampling (no smoothing, no new mixels).
WEAPON_SCALE = {"iron_knife": 0.62, "bone_blade": 0.62, "spirit_fang": 0.62}
RETIRED_ASSETS = (
    "weapons/hunting_knife.png", "weapons/short_sword.png", "weapons/hunting_spear.png",
    "weapons/light_axe.png", "weapons/claw_gauntlet.png",
)


def verify_alpha(source: Image.Image, label: str) -> Image.Image:
    image = source.convert("RGBA")
    histogram = image.getchannel("A").histogram()
    total = image.width * image.height
    clear = histogram[0] / total
    if clear < 0.40:
        raise SystemExit(f"{label}: alpha channel is not real ({clear:.1%} transparent)")
    print(f"alpha-ok {label}: {clear:.1%} transparent")
    return image


def halve(image: Image.Image) -> Image.Image:
    """Area-average 2x2 blocks without dark/light fringes (premultiplied alpha)."""
    alpha = image.getchannel("A")
    out = image.reduce(REDUCE)
    reduced_alpha = alpha.reduce(REDUCE)
    px = out.load()
    ap = reduced_alpha.load()
    for y in range(out.height):
        for x in range(out.width):
            value = ap[x, y]
            if value == 0:
                px[x, y] = (0, 0, 0, 0)
            elif value < 255:
                r, g, b, _ = px[x, y]
                px[x, y] = (
                    min(255, round(r * 255 / value)),
                    min(255, round(g * 255 / value)),
                    min(255, round(b * 255 / value)),
                    value,
                )
    out.putalpha(reduced_alpha)
    # Drop the faint AI haze so silhouettes read as clean pixel art.
    cleaned = out.getchannel("A").point(lambda value: 0 if value < 40 else (255 if value > 220 else value))
    out.putalpha(cleaned)
    return out


def column_runs(image: Image.Image) -> list[list[int]]:
    alpha = image.getchannel("A").load()
    width, height = image.size
    coverage = [0] * width
    for x in range(width):
        coverage[x] = sum(1 for y in range(height) if alpha[x, y] > ALPHA_SOLID)
    runs: list[list[int]] = []
    start = None
    gap = 0
    for x in range(width):
        if coverage[x] > 0:
            if start is None:
                start = x
            gap = 0
            last = x
        elif start is not None:
            gap += 1
            if gap > 12:
                runs.append([start, last + 1])
                start = None
    if start is not None:
        runs.append([start, last + 1])
    return runs


def fit_runs(runs: list[list[int]], count: int, image: Image.Image) -> list[list[int]]:
    coverage = image.getchannel("A")
    coverage = coverage.point(lambda value: 255 if value > ALPHA_SOLID else 0).resize((image.width, 1), Image.Resampling.BOX)
    column_sum = [coverage.getpixel((x, 0)) for x in range(image.width)]
    while len(runs) > count:
        gaps = [runs[i + 1][0] - runs[i][1] for i in range(len(runs) - 1)]
        index = gaps.index(min(gaps))
        runs[index] = [runs[index][0], runs[index + 1][1]]
        del runs[index + 1]
    while len(runs) < count:
        index = max(range(len(runs)), key=lambda i: runs[i][1] - runs[i][0])
        start, end = runs[index]
        margin = (end - start) // 6
        cut = min(range(start + margin, end - margin), key=lambda x: column_sum[x] * 1000 + abs(x - (start + end) // 2) / 1000)
        runs[index] = [start, cut]
        runs.insert(index + 1, [cut, end])
    return runs


def frame_bbox(image: Image.Image, run: list[int]) -> tuple[int, int, int, int]:
    region = image.crop((run[0], 0, run[1], image.height)).getchannel("A").point(lambda value: 255 if value > ALPHA_SOLID else 0)
    box = region.getbbox()
    return (box[0] + run[0], box[1], box[2] + run[0], box[3])


def hood_anchor(image: Image.Image, box: tuple[int, int, int, int]) -> float:
    """Mean x of solid pixels in the top of the silhouette (the hood), so the
    body does not jitter when a fist or the cape changes the bounding box."""
    alpha = image.getchannel("A").load()
    top = box[1]
    bottom = top + max(4, int((box[3] - box[1]) * 0.26))
    total = 0
    count = 0
    for y in range(top, bottom):
        for x in range(box[0], box[2]):
            if alpha[x, y] > 128:
                total += x
                count += 1
    return total / max(1, count)


def clamp(value: float, low: float, high: float) -> float:
    return max(low, min(high, value))


def remove_strays(image: Image.Image, min_area: int = 2000) -> Image.Image:
    """Drop detached alpha islands left by the generator's cape artefacts.

    Some frames carry a small cape fragment floating at the right edge, fully
    disconnected from the body. Keeping it makes the next cell look dirty, so
    only components of at least min_area pixels survive.
    """
    alpha = image.getchannel("A").point(lambda value: 255 if value > ALPHA_SOLID else 0)
    pixels = alpha.load()
    width, height = image.size
    seen = set()
    components: list[list[tuple[int, int]]] = []
    for y in range(height):
        for x in range(width):
            if pixels[x, y] != 255 or (x, y) in seen:
                continue
            stack = [(x, y)]
            seen.add((x, y))
            component = []
            while stack:
                cx, cy = stack.pop()
                component.append((cx, cy))
                for nx, ny in ((cx - 1, cy), (cx + 1, cy), (cx, cy - 1), (cx, cy + 1)):
                    if 0 <= nx < width and 0 <= ny < height and (nx, ny) not in seen and pixels[nx, ny] == 255:
                        seen.add((nx, ny))
                        stack.append((nx, ny))
            components.append(component)
    if len(components) <= 1:
        return image
    pixels = image.load()
    for component in components:
        if len(component) >= min_area:
            continue
        for x, y in component:
            pixels[x, y] = (0, 0, 0, 0)
    return image


def is_skin(r: int, g: int, b: int, a: int) -> bool:
	"""Bare-skin fist test: warm orange, existing alpha, not dark leather."""
	return (
		a > 128 and r > 145 and 55 < g < 185 and 35 < b < 150
		and (r - g) > 38 and (r - b) > 55
	)


def detect_fist(strip: Image.Image, index: int, cell_w: int, cell_h: int, hint: tuple[float, float]) -> tuple[float, float]:
	"""Snap the weapon anchor to the REAL skin fist of each frame.

	The old anchors were read by hand and often sat on the glove, the belt or
	empty space. This searches a bounded window around the legacy hint for
	connected skin blobs and returns the centroid of the closest one (the
	face blob is excluded). Pure PIL, so the pipeline has no extra dependency.
	"""
	hx, hy = hint
	x0 = max(0, min(cell_w - 1, int(round(hx)) - 110))
	y0 = max(0, min(cell_h - 1, int(round(hy)) - 110))
	x1 = min(cell_w, x0 + 220)
	y1 = min(cell_h, y0 + 220)
	region = strip.crop((index * cell_w + x0, y0, index * cell_w + x1, y1))
	w, h = region.size
	px = region.load()
	seen: set[tuple[int, int]] = set()
	best: tuple[float, float] | None = None
	best_dist = 1.0e20
	for cy in range(h):
		for cx in range(w):
			if (cx, cy) in seen:
				continue
			r, g, b, a = px[cx, cy]
			if not is_skin(r, g, b, a):
				continue
			queue = deque([(cx, cy)])
			seen.add((cx, cy))
			points: list[tuple[int, int]] = []
			while queue:
				nx0, ny0 = queue.popleft()
				points.append((nx0, ny0))
				for nx, ny in ((nx0 + 1, ny0), (nx0 - 1, ny0), (nx0, ny0 + 1), (nx0, ny0 - 1)):
					if 0 <= nx < w and 0 <= ny < h and (nx, ny) not in seen:
						rr, gg, bb, aa = px[nx, ny]
						if is_skin(rr, gg, bb, aa):
							seen.add((nx, ny))
							queue.append((nx, ny))
			if len(points) < 10:
				continue
			fy = sum(p[1] for p in points) / len(points) + y0
			# The face is a huge skin blob high in the cell: never anchor there.
			if len(points) > 600 and fy < cell_h * 0.42:
				continue
			fx = sum(p[0] for p in points) / len(points) + x0
			dist = (fx - hx) ** 2 + (fy - hy) ** 2
			if dist < best_dist:
				best_dist = dist
				best = (fx, fy)
	return best if best is not None else hint


def build_strip(
	name: str,
    source: Image.Image,
    count: int,
    align: str,
    fps: float,
    loop: bool,
    review: dict,
) -> dict:
    image = halve(source)
    runs = fit_runs(column_runs(image), count, image)
    boxes = [frame_bbox(image, run) for run in runs]
    factor = SHEET_SCALE.get(name, 1.0)
    if abs(factor - 1.0) > 0.001:
        image = image.resize(
            (round(image.width * factor), round(image.height * factor)), Image.Resampling.LANCZOS
        )
        print(f"normalised {name}: x{factor:.3f}")
        runs = fit_runs(column_runs(image), count, image)
        boxes = [frame_bbox(image, run) for run in runs]
    hands = [HAND_ANCHORS.get(name, {}).get(index) for index in range(count)]
    anchors = [(hood_anchor(image, box), box) for box in boxes]
    cell_w = max(box[2] - box[0] for _, box in anchors) + PAD * 2
    if align == "air":
        top = min(box[1] for _, box in anchors)
        cell_h = max(box[3] for _, box in anchors) - top + PAD * 2
    else:
        cell_h = max(box[3] - box[1] for _, box in anchors) + PAD * 2
    strip = Image.new("RGBA", (cell_w * count, cell_h), (0, 0, 0, 0))
    frames = []
    for index, ((hood, box), hand) in enumerate(zip(anchors, hands)):
        frame = remove_strays(image.crop(box))
        origin_x = index * cell_w + cell_w // 2 - int(round(hood - box[0]))
        # Hood centring can push a wide cape/fist outside its cell. Clamp it
        # so nothing ever bleeds into the neighbouring frame.
        origin_x = clamp(
            origin_x,
            index * cell_w + PAD,
            (index + 1) * cell_w - PAD - frame.width,
        )
        if align == "air":
            origin_y = box[1] - top + PAD
        else:
            origin_y = cell_h - PAD - frame.height
        strip.alpha_composite(frame, (origin_x, origin_y))
        offset = HAND_ANCHORS.get(name, {}).get(index)
        rough_hint = (
            (cell_w * 0.5 + offset[0] * factor, cell_h * 0.5 + offset[1] * factor)
            if offset is not None else (cell_w * 0.5, cell_h * 0.5)
        )
        local = detect_fist(strip, index, cell_w, cell_h, rough_hint)
        frames.append({
            "hand": [round(local[0], 1), round(local[1], 1)],
            "feet": round(cell_h - PAD - origin_y, 1) if align == "ground" else round(origin_y + frame.height, 1),
            "body_left": box[0] - origin_x,
        })
    target = OUT / "haniko" / f"{name}.png"
    target.parent.mkdir(parents=True, exist_ok=True)
    strip.save(target, optimize=True)
    review[name] = (strip, frames, cell_w, cell_h)
    print(f"wrote haniko/{name}.png cells={count} cell={cell_w}x{cell_h} hands={[f['hand'] for f in frames]}")
    entry = {"file": f"haniko/{name}.png", "frames": count, "fps": fps, "loop": loop, "cell": [cell_w, cell_h], "anchors": frames}
    return entry


def source_path(file: str) -> Path:
    return (RAW2 if file.startswith("hanikodos/") else RAW) / file.split("/", 1)[-1]


def build_weapons(review: dict) -> dict:
    weapons = {}
    for file, ids in WEAPON_PACKS.items():
        image = halve(verify_alpha(Image.open(source_path(file)), file))
        detected = column_runs(image)
        # The source pack still has four weapons; the game keeps only the
        # first three. Never merge the first two into one oversized sprite.
        runs = detected[:len(ids)] if len(detected) >= len(ids) else fit_runs(detected, len(ids), image)
        row = []
        for weapon_id, run in zip(ids, runs):
            box = frame_bbox(image, run)
            pad = 2
            sprite = image.crop((box[0] - pad, box[1] - pad, box[2] + pad, box[3] + pad))
            factor = WEAPON_SCALE.get(weapon_id, 1.0)
            grip = GRIP_OFFSETS[weapon_id]
            if abs(factor - 1.0) > 0.001:
                sprite = sprite.resize(
                    (max(1, round(sprite.width * factor)), max(1, round(sprite.height * factor))),
                    Image.Resampling.NEAREST,
                )
                grip = (grip[0] * factor, grip[1] * factor)
            target = OUT / "weapons" / f"{weapon_id}.png"
            target.parent.mkdir(parents=True, exist_ok=True)
            sprite.save(target, optimize=True)
            weapons[weapon_id] = {
                "file": f"weapons/{weapon_id}.png",
                "size": [sprite.width, sprite.height],
                "grip": [round(grip[0], 1), round(grip[1], 1)],
            }
            row.append((weapon_id, sprite))
            print(f"wrote weapons/{weapon_id}.png {sprite.size}")
        review[file] = row
    return weapons


def draw_review(review: dict) -> None:
    scale = 0.5
    widths = [
        int(v[0].width * scale) + 20 * len(v[1]) + 40
        for k, v in review.items() if k in SHEETS
    ]
    height = sum(int(v[0].height * scale) + 46 for k, v in review.items() if k in SHEETS) + 480
    board = Image.new("RGBA", (max(widths) + 40, height), (58, 62, 60, 255))
    draw = ImageDraw.Draw(board)
    y = 10
    for name in SHEETS:
        strip, frames, cell_w, cell_h = review[name]
        draw.text((20, y), f"{name}  cell {cell_w}x{cell_h}", fill=(244, 234, 208))
        # Paste each cell separately with a real empty gap. No divider lines:
        # a line can never touch a cape or fist this way.
        cell_thumb_w = int(cell_w * scale)
        thumb_h = int(cell_h * scale)
        for index, frame in enumerate(frames):
            cell = strip.crop((index * cell_w, 0, (index + 1) * cell_w, cell_h))
            cell = cell.resize((cell_thumb_w, thumb_h), Image.Resampling.LANCZOS)
            x0 = 20 + index * (cell_thumb_w + 18)
            board.alpha_composite(cell, (x0, y + 16))
            if frame["hand"]:
                hx = x0 + frame["hand"][0] * scale
                hy = y + 16 + frame["hand"][1] * scale
                draw.ellipse((hx - 4, hy - 4, hx + 4, hy + 4), outline=(80, 220, 255), width=2)
        y += thumb_h + 46
    for file, row in review.items():
        if file not in WEAPON_PACKS:
            continue
        for weapon_id, sprite in row:
            thumb = sprite.resize((sprite.width // 2, sprite.height // 2), Image.Resampling.LANCZOS)
            board.alpha_composite(thumb, (20, y))
            draw.text((20 + thumb.width + 12, y + thumb.height // 2 - 6), weapon_id, fill=(244, 234, 208))
            y += thumb.height + 14
    board.convert("RGB").save(SHOTS / "haniko_sheets_review.png")


def write_gdscript(manifest: dict) -> None:
    """Emit code-facing constants so Godot never needs to parse JSON at runtime."""
    lines = [
        "# GENERATED by tools/prepare_haniko_sheets.py — do not edit by hand.",
        "class_name SHHanikoAnim",
        "extends RefCounted",
        "",
        "## Frame geometry and WeaponPivot anchors for the Haniko pixel-art sheets.",
        'const ART := "res://assets/soulhunters/"',
        "const ANIMS := {",
    ]
    for name, anim in manifest["animations"].items():
        cell_w, cell_h = anim["cell"]
        hands = ", ".join(
            "null" if not anchor["hand"] else "Vector2(%g, %g)" % tuple(anchor["hand"])
            for anchor in anim["anchors"]
        )
        lines.extend([
            f"    {name!r}: {{".replace("'", '"'),
            f'        "texture": ART + "{anim["file"]}",',
            f'        "frames": {anim["frames"]},',
            f'        "fps": {anim["fps"]},',
            f'        "loop": {str(anim["loop"]).lower()},',
            f"        \"cell\": Vector2({cell_w}, {cell_h}),",
            f'        "ground": {cell_h - PAD},',
            f'        "hands": [{hands}],',
            "    },",
        ])
    lines.append("}")
    lines.append("const GRIPS := {")
    for weapon_id, weapon in manifest["weapons"].items():
        gx, gy = weapon["grip"]
        lines.append(f'    "{weapon_id}": Vector2({gx}, {gy}),')
    lines.append("}")
    target = ROOT / "scripts" / "soulhunters" / "haniko_anim_data.gd"
    target.write_text("\n".join(lines) + "\n", encoding="utf-8")
    print(f"wrote {target.relative_to(ROOT).as_posix()}")


def update_asset_index(manifest: dict) -> None:
    """Keep the project-wide runtime manifest in sync with the new sheets."""
    path = OUT / "index.json"
    index = json.loads(path.read_text(encoding="utf-8")) if path.exists() else {"generated_with": "", "assets": []}
    assets: list[str] = index.get("assets", [])
    for animation in manifest["animations"].values():
        relative = animation["file"]
        if relative not in assets:
            assets.append(relative)
    for weapon in manifest["weapons"].values():
        relative = weapon["file"]
        if relative not in assets:
            assets.append(relative)
    index["assets"] = [asset for asset in assets if asset not in RETIRED_ASSETS]
    path.write_text(json.dumps(index, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print(f"updated index.json ({len(assets)} assets)")


def main() -> None:
    manifest = {"source": "Gemini pixel-art sheets, user supplied 2026-12-18", "animations": {}, "weapons": {}}
    review: dict = {}
    for name, (file, count, align, fps, loop) in SHEETS.items():
        source = verify_alpha(Image.open(source_path(file)), file)
        manifest["animations"][name] = build_strip(name, source, count, align, fps, loop, review)
    manifest["weapons"] = build_weapons(review)
    target = OUT / "haniko" / "manifest.json"
    target.write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
    SHOTS.mkdir(parents=True, exist_ok=True)
    update_asset_index(manifest)
    write_gdscript(manifest)
    draw_review(review)
    print("wrote haniko/manifest.json and tools/shots/haniko_sheets_review.png")


if __name__ == "__main__":
    main()
