#!/usr/bin/env python3
"""Normalize generated battle-slice rasters: matte paper, fit canvas, export PNG."""

from __future__ import annotations

import argparse
from collections import deque
from pathlib import Path

from PIL import Image, ImageFilter


def parse_size(value: str) -> tuple[int, int]:
    w_text, h_text = value.lower().split("x", 1)
    return int(w_text), int(h_text)


def color_dist(a: tuple[int, ...], b: tuple[int, ...]) -> float:
    return ((a[0] - b[0]) ** 2 + (a[1] - b[1]) ** 2 + (a[2] - b[2]) ** 2) ** 0.5


def median_border(im: Image.Image) -> tuple[int, int, int]:
    rgb = im.convert("RGB")
    w, h = rgb.size
    samples: list[tuple[int, int, int]] = []
    for x in range(w):
        samples.append(rgb.getpixel((x, 0)))
        samples.append(rgb.getpixel((x, h - 1)))
    for y in range(h):
        samples.append(rgb.getpixel((0, y)))
        samples.append(rgb.getpixel((w - 1, y)))
    samples.sort()
    return samples[len(samples) // 2]


def matte_paper(im: Image.Image, threshold: float = 38.0, feather: int = 1) -> Image.Image:
    rgb = im.convert("RGB")
    w, h = rgb.size
    bg = median_border(rgb)
    pix = rgb.load()
    visited = [[False] * w for _ in range(h)]
    bg_mask = Image.new("L", (w, h), 0)
    mask_pix = bg_mask.load()
    q: deque[tuple[int, int]] = deque()

    def maybe_seed(x: int, y: int) -> None:
        if visited[y][x]:
            return
        if color_dist(pix[x, y], bg) <= threshold:
            visited[y][x] = True
            q.append((x, y))

    for x in range(w):
        maybe_seed(x, 0)
        maybe_seed(x, h - 1)
    for y in range(h):
        maybe_seed(0, y)
        maybe_seed(w - 1, y)

    while q:
        x, y = q.popleft()
        mask_pix[x, y] = 255
        for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
            if 0 <= nx < w and 0 <= ny < h and not visited[ny][nx]:
                if color_dist(pix[nx, ny], bg) <= threshold:
                    visited[ny][nx] = True
                    q.append((nx, ny))

    if feather > 0:
        bg_mask = bg_mask.filter(ImageFilter.GaussianBlur(radius=feather))

    rgba = rgb.convert("RGBA")
    out = []
    mask_data = list(bg_mask.get_flattened_data())
    src = list(rgba.get_flattened_data())
    for (r, g, b, _), m in zip(src, mask_data):
        alpha = 255 - m
        if alpha <= 8:
            out.append((0, 0, 0, 0))
        else:
            out.append((r, g, b, alpha))
    rgba.putdata(out)
    return bleed_fringe(rgba)


def bleed_fringe(im: Image.Image) -> Image.Image:
    """Push interior color into semi-transparent fringe to kill paper halos."""
    rgba = im.convert("RGBA")
    w, h = rgba.size
    pix = rgba.load()
    for _ in range(3):
        updates: list[tuple[int, int, tuple[int, int, int, int]]] = []
        for y in range(h):
            for x in range(w):
                r, g, b, a = pix[x, y]
                if a == 0 or a >= 250:
                    continue
                best = None
                best_a = a
                for nx, ny in (
                    (x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1),
                    (x - 1, y - 1), (x + 1, y - 1), (x - 1, y + 1), (x + 1, y + 1),
                ):
                    if 0 <= nx < w and 0 <= ny < h:
                        nr, ng, nb, na = pix[nx, ny]
                        if na > best_a:
                            best_a = na
                            best = (nr, ng, nb)
                if best is not None:
                    # If fringe is still paper-light, replace with neighbor ink.
                    if r + g + b > best[0] + best[1] + best[2] + 24:
                        updates.append((x, y, (best[0], best[1], best[2], a)))
        for x, y, color in updates:
            pix[x, y] = color
    return rgba


def fit_on_canvas(im: Image.Image, size: tuple[int, int], pad: int = 8) -> Image.Image:
    canvas = Image.new("RGBA", size, (0, 0, 0, 0))
    max_w = max(1, size[0] - pad * 2)
    max_h = max(1, size[1] - pad * 2)
    fitted = im.copy()
    fitted.thumbnail((max_w, max_h), Image.Resampling.LANCZOS)
    x = (size[0] - fitted.width) // 2
    y = size[1] - pad - fitted.height
    canvas.paste(fitted, (x, y), fitted)
    return canvas


def fit_center(im: Image.Image, size: tuple[int, int], pad: int = 6) -> Image.Image:
    canvas = Image.new("RGBA", size, (0, 0, 0, 0))
    max_w = max(1, size[0] - pad * 2)
    max_h = max(1, size[1] - pad * 2)
    fitted = im.copy()
    fitted.thumbnail((max_w, max_h), Image.Resampling.LANCZOS)
    x = (size[0] - fitted.width) // 2
    y = (size[1] - fitted.height) // 2
    canvas.paste(fitted, (x, y), fitted)
    return canvas


def crop_opaque(im: Image.Image, margin: int = 4) -> Image.Image:
    alpha = im.getchannel("A")
    bbox = alpha.getbbox()
    if bbox is None:
        return im
    l, t, r, b = bbox
    l = max(0, l - margin)
    t = max(0, t - margin)
    r = min(im.width, r + margin)
    b = min(im.height, b + margin)
    return im.crop((l, t, r, b))


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("src")
    parser.add_argument("dst")
    parser.add_argument("--size", required=True)
    parser.add_argument("--matte", action="store_true")
    parser.add_argument("--threshold", type=float, default=38.0)
    parser.add_argument("--anchor", choices=("bottom", "center", "stretch"), default="center")
    parser.add_argument("--keep-bg", action="store_true")
    args = parser.parse_args()

    src = Image.open(args.src)
    size = parse_size(args.size)
    if args.keep_bg:
        out = src.convert("RGB").resize(size, Image.Resampling.LANCZOS)
    else:
        work = matte_paper(src, threshold=args.threshold) if args.matte else src.convert("RGBA")
        work = crop_opaque(work)
        if args.anchor == "stretch":
            out = work.resize(size, Image.Resampling.LANCZOS)
        elif args.anchor == "bottom":
            out = fit_on_canvas(work, size)
        else:
            out = fit_center(work, size)
    Path(args.dst).parent.mkdir(parents=True, exist_ok=True)
    out.save(args.dst)
    print(f"wrote {args.dst} {out.size} {out.mode}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
