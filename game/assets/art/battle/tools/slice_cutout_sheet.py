#!/usr/bin/env python3
"""Split a cutout sheet into separate part PNGs by opaque blobs."""

from __future__ import annotations

from pathlib import Path

from PIL import Image

import sys

sys.path.insert(0, str(Path(__file__).resolve().parent))
from normalize_asset import crop_opaque, matte_paper  # noqa: E402


def blobs(mask: Image.Image, min_area: int = 400) -> list[tuple[int, int, int, int]]:
    w, h = mask.size
    pix = mask.load()
    seen = [[False] * w for _ in range(h)]
    boxes: list[tuple[int, int, int, int, int]] = []
    for y in range(h):
        for x in range(w):
            if seen[y][x] or pix[x, y] < 16:
                continue
            stack = [(x, y)]
            seen[y][x] = True
            minx = maxx = x
            miny = maxy = y
            area = 0
            while stack:
                cx, cy = stack.pop()
                area += 1
                minx = min(minx, cx)
                maxx = max(maxx, cx)
                miny = min(miny, cy)
                maxy = max(maxy, cy)
                for nx, ny in ((cx - 1, cy), (cx + 1, cy), (cx, cy - 1), (cx, cy + 1)):
                    if 0 <= nx < w and 0 <= ny < h and not seen[ny][nx] and pix[nx, ny] >= 16:
                        seen[ny][nx] = True
                        stack.append((nx, ny))
            if area >= min_area:
                boxes.append((minx, miny, maxx + 1, maxy + 1, area))
    boxes.sort(key=lambda b: b[0])
    return [(a, b, c, d) for a, b, c, d, _ in boxes]


def main() -> int:
    root = Path(__file__).resolve().parents[1]
    src = Image.open(root / "cutout" / "qingyan_cutout_sheet_src.jpg")
    matted = matte_paper(src, threshold=46)
    alpha = matted.getchannel("A")
    names = ["hat_head", "torso", "sword_arm", "robe_hem", "legs_boots", "ground_shadow"]
    boxes = blobs(alpha)
    out_dir = root / "cutout"
    print("blobs", len(boxes), boxes)
    for i, box in enumerate(boxes[:6]):
        part = crop_opaque(matted.crop(box), margin=2)
        name = names[i] if i < len(names) else f"part_{i}"
        path = out_dir / f"qingyan_{name}.png"
        part.save(path)
        print("wrote", path, part.size)
    matted.save(out_dir / "qingyan_cutout_sheet.png")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
