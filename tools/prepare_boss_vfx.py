#!/usr/bin/env python3
"""Cut the 8 VFX pieces using alpha components, masking overlapping neighbours."""

from collections import deque
from pathlib import Path

from PIL import Image

SRC = Path(r"C:/Users/emanu/Desktop")
OUT = Path(r"C:/Users/emanu/Desktop/SoulAnimal-Hunters/assets/soulhunters/vfx")
OUT.mkdir(parents=True, exist_ok=True)
REVIEW = Path(r"C:/Users/emanu/WorkBuddy AI/2026-12-18-12-34-33/_tmp_hanikodos")

SHEETS = [
    ("Gemini_Generated_Image (3).png", [
        "vfx_onda_pisoton", "vfx_ola_bramido", "vfx_lanza_runica", "vfx_geiser_agua",
    ]),
    ("Gemini_Generated_Image (4).png", [
        "vfx_tajo_embestida", "vfx_espiral_carga", "vfx_chorro_cascada", "vfx_halo_portal",
    ]),
]


def label_components(im: Image.Image) -> tuple[list[dict], list[int], int, int]:
    alpha = im.getchannel("A").point(lambda v: 255 if v > 40 else 0)
    px = alpha.load()
    w, h = im.size
    labels = [0] * (w * h)
    comps = []
    label = 0
    for y in range(h):
        for x in range(w):
            idx = y * w + x
            if px[x, y] == 0 or labels[idx]:
                continue
            label += 1
            queue = deque([(x, y)])
            labels[idx] = label
            x0 = x1 = x
            y0 = y1 = y
            count = 0
            while queue:
                cx, cy = queue.popleft()
                count += 1
                x0, x1 = min(x0, cx), max(x1, cx)
                y0, y1 = min(y0, cy), max(y1, cy)
                for nx, ny in ((cx - 1, cy), (cx + 1, cy), (cx, cy - 1), (cx, cy + 1)):
                    if 0 <= nx < w and 0 <= ny < h:
                        j = ny * w + nx
                        if not labels[j] and px[nx, ny]:
                            labels[j] = label
                            queue.append((nx, ny))
            if count > 80:
                comps.append({"label": label, "area": count, "bbox": (x0, y0, x1, y1),
                              "cx": (x0 + x1) / 2, "cy": (y0 + y1) / 2})
    return comps, labels, w, h


def main() -> None:
    board = Image.new("RGB", (1400, 1000), (255, 0, 255))
    positions = [(10, 10), (480, 10), (950, 10), (10, 350), (480, 350), (950, 350), (10, 690), (480, 690)]
    index = 0
    for filename, names in SHEETS:
        sheet = Image.open(SRC / filename).convert("RGBA")
        src = sheet.load()
        comps, labels, w, h = label_components(sheet)
        mains = sorted(comps, key=lambda c: c["area"], reverse=True)[:4]
        if filename.startswith("Gemini_Generated_Image (3)"):
            mains.sort(key=lambda c: (c["cy"] > 350, c["cx"]))
        else:
            mains.sort(key=lambda c: c["cx"])
        main_labels = {c["label"] for c in mains}
        for name, comp in zip(names, mains):
            only_main = name == "vfx_tajo_embestida"
            x0, y0, x1, y1 = comp["bbox"]
            pad = 10
            bx0, by0 = max(0, x0 - pad), max(0, y0 - pad)
            bx1, by1 = min(w, x1 + pad), min(h, y1 + pad)
            out = Image.new("RGBA", (bx1 - bx0, by1 - by0), (0, 0, 0, 0))
            dst = out.load()
            for y in range(by0, by1):
                for x in range(bx0, bx1):
                    lab = labels[y * w + x]
                    if lab == 0:
                        continue
                    if lab in main_labels and lab != comp["label"]:
                        continue
                    if only_main and lab != comp["label"]:
                        continue
                    dst[x - bx0, y - by0] = src[x, y]
            out.save(OUT / f"{name}.png", optimize=True)
            print("wrote", name, out.size)
            px, py = positions[index]
            thumb = out.copy()
            thumb.thumbnail((450, 320), Image.Resampling.LANCZOS)
            bg = Image.new("RGBA", thumb.size, (255, 0, 255, 255))
            bg.alpha_composite(thumb)
            board.paste(bg.convert("RGB"), (px, py))
            index += 1
    board.save(REVIEW / "vfx_cut_review.png")
    print("review written")


if __name__ == "__main__":
    main()
