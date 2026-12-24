#!/usr/bin/env python3
"""Rematte Qingyan portraits: conservative paper key + fringe color bleed."""

from __future__ import annotations

from collections import deque
from pathlib import Path

from PIL import Image, ImageFilter

ROOT = Path(__file__).resolve().parents[1]
TEMP = ROOT / "temp"


def color_dist(a: tuple[int, ...], b: tuple[int, ...]) -> float:
    return ((a[0] - b[0]) ** 2 + (a[1] - b[1]) ** 2 + (a[2] - b[2]) ** 2) ** 0.5


def median_border(rgb: Image.Image) -> tuple[int, int, int]:
    w, h = rgb.size
    samples = [rgb.getpixel((x, 0)) for x in range(w)]
    samples += [rgb.getpixel((x, h - 1)) for x in range(w)]
    samples += [rgb.getpixel((0, y)) for y in range(h)]
    samples += [rgb.getpixel((w - 1, y)) for y in range(h)]
    samples.sort()
    return samples[len(samples) // 2]


def keep_largest(im: Image.Image) -> Image.Image:
    alpha = im.getchannel("A")
    w, h = im.size
    pix = alpha.load()
    seen = [[False] * w for _ in range(h)]
    best: list[tuple[int, int]] = []
    for y in range(h):
        for x in range(w):
            if seen[y][x] or pix[x, y] < 16:
                continue
            q: deque[tuple[int, int]] = deque([(x, y)])
            seen[y][x] = True
            comp = [(x, y)]
            while q:
                cx, cy = q.popleft()
                for nx, ny in ((cx - 1, cy), (cx + 1, cy), (cx, cy - 1), (cx, cy + 1)):
                    if 0 <= nx < w and 0 <= ny < h and not seen[ny][nx] and pix[nx, ny] >= 16:
                        seen[ny][nx] = True
                        q.append((nx, ny))
                        comp.append((nx, ny))
            if len(comp) > len(best):
                best = comp
    keep = set(best)
    out = im.copy()
    op = out.load()
    for y in range(h):
        for x in range(w):
            if (x, y) not in keep:
                op[x, y] = (0, 0, 0, 0)
    return out


def matte(path: Path, threshold: float = 36.0) -> Image.Image:
    rgb = Image.open(path).convert("RGB")
    w, h = rgb.size
    bg = median_border(rgb)
    pix = rgb.load()
    visited = [[False] * w for _ in range(h)]
    mask = Image.new("L", (w, h), 0)
    mp = mask.load()
    q: deque[tuple[int, int]] = deque()

    def seed(x: int, y: int) -> None:
        if not visited[y][x] and color_dist(pix[x, y], bg) <= threshold:
            visited[y][x] = True
            q.append((x, y))

    for x in range(w):
        seed(x, 0)
        seed(x, h - 1)
    for y in range(h):
        seed(0, y)
        seed(w - 1, y)
    while q:
        x, y = q.popleft()
        mp[x, y] = 255
        for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
            if 0 <= nx < w and 0 <= ny < h and not visited[ny][nx]:
                if color_dist(pix[nx, ny], bg) <= threshold:
                    visited[ny][nx] = True
                    q.append((nx, ny))

    mask = mask.filter(ImageFilter.GaussianBlur(0.6))
    rgba = rgb.convert("RGBA")
    src = list(rgba.get_flattened_data())
    bg_mask = list(mask.get_flattened_data())
    out = []
    for (r, g, b, _), m in zip(src, bg_mask):
        a = 255 - m
        out.append((0, 0, 0, 0) if a <= 8 else (r, g, b, a))
    rgba.putdata(out)
    rgba = keep_largest(rgba)
    rgba = bleed_fringe(rgba, bg)
    bbox = rgba.getchannel("A").getbbox()
    if bbox is None:
        return rgba
    l, t, r, b = bbox
    return rgba.crop((max(0, l - 3), max(0, t - 3), min(w, r + 3), min(h, b + 3)))


def _lum(rgb: tuple[int, int, int]) -> float:
    return (rgb[0] + rgb[1] + rgb[2]) / 3.0


def bleed_fringe(im: Image.Image, bg: tuple[int, int, int]) -> Image.Image:
    """Keep pale robe interiors, but recolor light edge pixels so they do not halo on paper."""
    rgba = im.convert("RGBA")
    w, h = rgba.size
    pix = rgba.load()
    for _ in range(5):
        updates: list[tuple[int, int, tuple[int, int, int, int]]] = []
        for y in range(h):
            for x in range(w):
                r, g, b, a = pix[x, y]
                if a == 0:
                    continue
                best = None
                best_score = 1e9
                near_empty = False
                for nx, ny in (
                    (x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1),
                    (x - 1, y - 1), (x + 1, y - 1), (x - 1, y + 1), (x + 1, y + 1),
                ):
                    if 0 <= nx < w and 0 <= ny < h:
                        nr, ng, nb, na = pix[nx, ny]
                        if na <= 8:
                            near_empty = True
                        elif na >= max(a, 40):
                            score = _lum((nr, ng, nb)) - na * 0.02
                            if score < best_score:
                                best_score = score
                                best = (nr, ng, nb, na)
                if best is None:
                    continue
                lum = _lum((r, g, b))
                paperish = color_dist((r, g, b), bg) < 56
                lighter = lum > _lum(best[:3]) + 18
                if near_empty and a < 48 and (paperish or lum > 170):
                    updates.append((x, y, (0, 0, 0, 0)))
                elif near_empty and (paperish or lighter or lum > 168):
                    updates.append((x, y, (best[0], best[1], best[2], a)))
                elif paperish and a < 220:
                    updates.append((x, y, (best[0], best[1], best[2], a)))
        for x, y, color in updates:
            pix[x, y] = color
    return fill_transparent_rgb(rgba)


def fill_transparent_rgb(im: Image.Image) -> Image.Image:
    """Give fully transparent pixels nearby ink RGB so linear filtering does not pull paper white."""
    rgba = im.convert("RGBA")
    w, h = rgba.size
    pix = rgba.load()
    for _ in range(4):
        updates: list[tuple[int, int, tuple[int, int, int, int]]] = []
        for y in range(h):
            for x in range(w):
                r, g, b, a = pix[x, y]
                if a != 0:
                    continue
                acc = [0, 0, 0]
                n = 0
                for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                    if 0 <= nx < w and 0 <= ny < h:
                        nr, ng, nb, na = pix[nx, ny]
                        if na > 0 or (nr + ng + nb) > 0:
                            acc[0] += nr
                            acc[1] += ng
                            acc[2] += nb
                            n += 1
                if n:
                    updates.append((x, y, (acc[0] // n, acc[1] // n, acc[2] // n, 0)))
        for x, y, color in updates:
            pix[x, y] = color
    return rgba


def main() -> int:
    idle = matte(TEMP / "Swordmaster.jpeg")
    atk = matte(TEMP / "qingyan_attack_forward.jpg")
    idle.save(TEMP / "qingyan_idle_cutout.png")
    atk.save(TEMP / "qingyan_attack_cutout.png")
    print("idle", idle.size, "atk", atk.size)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
