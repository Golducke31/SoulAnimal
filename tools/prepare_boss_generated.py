#!/usr/bin/env python3
"""Convert generated boss cutouts (checkerboard background) to clean alpha PNGs."""

from __future__ import annotations

from collections import deque
from pathlib import Path

from PIL import Image

TMP = Path(r"C:/Users/emanu/WorkBuddy AI/2026-12-18-12-34-33/_tmp_hanikodos/generated")
OUT = Path(r"C:/Users/emanu/Desktop/SoulAnimal-Hunters/assets/soulhunters/boss/unified")
FILES = {
    "body": "Isolate_ONLY_the_deer_s_body_f_2026-12-20T20-57-20.png",
    "head": "Isolate_ONLY_the_deer_s_head_a_2026-12-20T20-58-17.png",
}


def is_checker(pixel: tuple[int, int, int]) -> bool:
    r, g, b = pixel[:3]
    return min(r, g, b) > 150 and max(r, g, b) - min(r, g, b) < 35


def cutout(im: Image.Image) -> Image.Image:
    src = im.convert("RGBA")
    px = src.load()
    w, h = src.size
    visited = bytearray(w * h)
    queue = deque()
    for x in range(w):
        for y in (0, h - 1):
            if is_checker(px[x, y]):
                queue.append((x, y))
                visited[y * w + x] = 1
    for y in range(h):
        for x in (0, w - 1):
            if is_checker(px[x, y]) and not visited[y * w + x]:
                queue.append((x, y))
                visited[y * w + x] = 1
    while queue:
        x, y = queue.popleft()
        for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
            if 0 <= nx < w and 0 <= ny < h:
                idx = ny * w + nx
                if not visited[idx] and is_checker(px[nx, ny]):
                    visited[idx] = 1
                    queue.append((nx, ny))
    for idx in range(w * h):
        if visited[idx]:
            x, y = idx % w, idx // w
            r, g, b, _ = px[x, y]
            px[x, y] = (r, g, b, 0)
    bbox = src.getchannel("A").point(lambda v: 255 if v > 8 else 0).getbbox()
    return src.crop(bbox)


def main() -> None:
    for key, filename in FILES.items():
        raw = cutout(Image.open(TMP / filename))
        print(key, "raw cutout", raw.size)
        if key == "body":
            target_h = 260
        else:
            target_h = 205
        scale = target_h / raw.height
        resized = raw.resize((round(raw.width * scale), target_h), Image.Resampling.LANCZOS)
        out = OUT / ("cuerpo_base.png" if key == "body" else "cabeza_cuello.png")
        resized.save(out, optimize=True)
        # origin: feet center for body, neck tongue base for head
        w, h = resized.size
        alpha = resized.getchannel("A").point(lambda v: 255 if v > 128 else 0)
        bottom = []
        for yy in range(max(0, h - 25), h):
            for xx in range(w):
                if alpha.getpixel((xx, yy)) > 0:
                    bottom.append(xx)
        origin_x = (min(bottom) + max(bottom)) // 2 if bottom else w // 2
        origin_y = h - 2
        print(out.name, resized.size, "origin", (origin_x, origin_y))
        # magenta review
        bg = Image.new("RGBA", resized.size, (255, 0, 255, 255))
        bg.alpha_composite(resized)
        bg.convert("RGB").save(TMP / (key + "_cut_review.png"))


if __name__ == "__main__":
    main()
