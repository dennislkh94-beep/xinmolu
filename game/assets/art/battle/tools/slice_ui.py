#!/usr/bin/env python3
"""Slice generated UI sources into nine-slice panel and 32px status icons."""

from __future__ import annotations

from pathlib import Path

from PIL import Image


def is_ink(px: tuple[int, int, int], paper: tuple[int, int, int], thresh: float = 28.0) -> bool:
    return ((px[0] - paper[0]) ** 2 + (px[1] - paper[1]) ** 2 + (px[2] - paper[2]) ** 2) ** 0.5 > thresh


def median_corner(im: Image.Image) -> tuple[int, int, int]:
    rgb = im.convert("RGB")
    samples = [rgb.getpixel((2, 2)), rgb.getpixel((rgb.width - 3, 2)), rgb.getpixel((2, rgb.height - 3))]
    samples.sort()
    return samples[1]


def make_panel(src: Path, dst: Path, size: int = 192) -> None:
    im = Image.open(src).convert("RGB")
    paper = median_corner(im)
    w, h = im.size
    pix = im.load()
    xs: list[int] = []
    ys: list[int] = []
    for y in range(h):
        for x in range(w):
            if is_ink(pix[x, y], paper, 22):
                xs.append(x)
                ys.append(y)
    if not xs:
        raise SystemExit("panel frame not found")
    pad = 10
    box = (
        max(0, min(xs) - pad),
        max(0, min(ys) - pad),
        min(w, max(xs) + pad + 1),
        min(h, max(ys) + pad + 1),
    )
    crop = im.crop(box).convert("RGBA")
    cw, ch = crop.size
    cpix = crop.load()
    paper_rgba = (*paper, 255)
    # Outside the outer ink stays transparent; interior filled with panel paper.
    for y in range(ch):
        for x in range(cw):
            r, g, b, _ = cpix[x, y]
            if is_ink((r, g, b), paper, 22):
                cpix[x, y] = (r, g, b, 255)
            else:
                # keep interior fill, knock out far exterior after we know bounds
                cpix[x, y] = (240, 235, 227, 255)
    # Knock out a 4px outer margin so nine-slice corners sit on transparency.
    margin = 4
    for y in range(ch):
        for x in range(cw):
            if x < margin or y < margin or x >= cw - margin or y >= ch - margin:
                r, g, b, a = cpix[x, y]
                if not is_ink((r, g, b), paper, 22):
                    cpix[x, y] = (0, 0, 0, 0)
    out = crop.resize((size, size), Image.Resampling.LANCZOS)
    # Restore a hard transparent outer rim after resampling.
    opix = out.load()
    rim = 3
    for y in range(size):
        for x in range(size):
            if x < rim or y < rim or x >= size - rim or y >= size - rim:
                r, g, b, _ = opix[x, y]
                if not is_ink((r, g, b), (240, 235, 227), 18):
                    opix[x, y] = (0, 0, 0, 0)
                else:
                    opix[x, y] = (r, g, b, 255)
    dst.parent.mkdir(parents=True, exist_ok=True)
    out.save(dst)
    print(f"wrote {dst} {out.size}")


def split_status(src: Path, dest_dir: Path) -> None:
    im = Image.open(src).convert("RGB")
    paper = median_corner(im)
    w, h = im.size
    pix = im.load()
    cols = [0] * w
    for x in range(w):
        for y in range(h):
            if is_ink(pix[x, y], paper, 26):
                cols[x] += 1
    # Find three blobs by scanning occupied columns.
    blobs: list[tuple[int, int]] = []
    in_blob = False
    start = 0
    for x, count in enumerate(cols):
        if count > 2 and not in_blob:
            in_blob = True
            start = x
        elif count <= 2 and in_blob:
            in_blob = False
            blobs.append((start, x))
    if in_blob:
        blobs.append((start, w))
    names = ["status_mo", "status_ya", "status_wei"]
    if len(blobs) < 3:
        # fallback equal thirds of occupied span
        occupied = [i for i, c in enumerate(cols) if c > 2]
        if not occupied:
            raise SystemExit("no status glyphs")
        left, right = occupied[0], occupied[-1]
        span = right - left + 1
        blobs = [
            (left, left + span // 3),
            (left + span // 3, left + 2 * span // 3),
            (left + 2 * span // 3, right + 1),
        ]
    blobs = blobs[:3]
    dest_dir.mkdir(parents=True, exist_ok=True)
    for name, (x0, x1) in zip(names, blobs):
        ys = [y for y in range(h) for x in range(x0, x1) if is_ink(pix[x, y], paper, 26)]
        y0, y1 = min(ys), max(ys) + 1
        pad = 8
        crop = im.crop((max(0, x0 - pad), max(0, y0 - pad), min(w, x1 + pad), min(h, y1 + pad)))
        rgba = Image.new("RGBA", crop.size, (0, 0, 0, 0))
        cp = crop.load()
        rp = rgba.load()
        for y in range(crop.height):
            for x in range(crop.width):
                p = cp[x, y]
                if is_ink(p, paper, 24):
                    rp[x, y] = (*p, 255)
        canvas = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
        fitted = rgba.copy()
        fitted.thumbnail((28, 28), Image.Resampling.LANCZOS)
        canvas.paste(fitted, ((32 - fitted.width) // 2, (32 - fitted.height) // 2), fitted)
        path = dest_dir / f"{name}.png"
        canvas.save(path)
        print(f"wrote {path}")


def paper_repeat(src: Path, dst: Path) -> None:
    tile = Image.open(src).convert("RGB")
    sheet = Image.new("RGB", (tile.width * 3, tile.height * 3))
    for y in range(3):
        for x in range(3):
            sheet.paste(tile, (x * tile.width, y * tile.height))
    sheet.save(dst)
    print(f"wrote {dst}")


if __name__ == "__main__":
    root = Path(__file__).resolve().parents[1]
    make_panel(root / "ui" / "panel_nine_src.jpg", root / "ui" / "panel_nine.png")
    split_status(root / "ui" / "status_row_src.jpg", root / "ui")
    paper_repeat(root / "ui" / "paper_tile.png", root / "preview" / "paper_3x3.png")
