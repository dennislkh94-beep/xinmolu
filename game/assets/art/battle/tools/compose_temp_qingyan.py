#!/usr/bin/env python3
"""Temporary Qingyan seed preview: matte and paste onto the 1280x720 battle capture."""

from __future__ import annotations

from collections import deque
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parents[1]
TEMP = ROOT / "temp"
PREVIEW = ROOT / "preview"

FIGURE = (307, 253, 162, 97)
NAME = (310, 334, 85, 17)
HP = (307, 351, 162, 12)
DEMON = (307, 364, 162, 5)
## 青煙 current-actor cell fill, sampled at the figure host corner.
EMPTY_FILL_SAMPLE = (309, 256)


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
            if seen[y][x] or pix[x, y] < 20:
                continue
            q: deque[tuple[int, int]] = deque([(x, y)])
            seen[y][x] = True
            comp = [(x, y)]
            while q:
                cx, cy = q.popleft()
                for nx, ny in ((cx - 1, cy), (cx + 1, cy), (cx, cy - 1), (cx, cy + 1)):
                    if 0 <= nx < w and 0 <= ny < h and not seen[ny][nx] and pix[nx, ny] >= 20:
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
    bbox = out.getchannel("A").getbbox()
    if bbox is None:
        return out
    l, t, r, b = bbox
    return out.crop((max(0, l - 3), max(0, t - 3), min(w, r + 3), min(h, b + 3)))


def matte(path: Path, threshold: float = 46.0) -> Image.Image:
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
    mask = mask.filter(ImageFilter.GaussianBlur(1))
    rgba = rgb.convert("RGBA")
    out = []
    for (r, g, b, _), m in zip(rgba.getdata(), mask.getdata()):
        a = 255 - m
        out.append((0, 0, 0, 0) if a <= 10 else (r, g, b, a))
    rgba.putdata(out)
    return keep_largest(rgba)


def hide_figure(base: Image.Image, orig: Image.Image) -> None:
    bg = orig.getpixel(EMPTY_FILL_SAMPLE)[:3]
    x, y, w, h = FIGURE
    base.paste(Image.new("RGBA", (w, h), bg + (255,)), (x, y))


def paste_sprite(
    base: Image.Image,
    sprite: Image.Image,
    body_h: int,
    x_bias: int,
) -> tuple[int, int, int, int]:
    fx, fy, fw, fh = FIGURE
    scale = body_h / sprite.height
    nw = max(1, int(round(sprite.width * scale)))
    nh = max(1, int(round(sprite.height * scale)))
    sp = sprite.resize((nw, nh), Image.Resampling.LANCZOS)
    px = fx + (fw - nw) // 2 + x_bias
    py = fy + fh - nh
    base.alpha_composite(sp, (px, py))
    return (px, py, nw, nh)


def restore_ui(base: Image.Image, orig: Image.Image) -> None:
    font = ImageFont.truetype(
        str(Path(__file__).resolve().parents[4] / "fonts" / "NotoSansTC-Regular.ttf"),
        11,
    )
    draw = ImageDraw.Draw(base)
    draw.text((312, 336), "青煙", font=font, fill=(44, 47, 51, 255))
    for x, y, w, h in (HP, DEMON):
        base.paste(orig.crop((x, y, x + w, y + h)), (x, y))


def make_preview(
    cap: Image.Image,
    sprite: Image.Image,
    out_name: str,
    x_bias: int,
    body_h: int,
) -> None:
    canvas = cap.copy()
    hide_figure(canvas, cap)
    placed = paste_sprite(canvas, sprite, body_h=body_h, x_bias=x_bias)
    restore_ui(canvas, cap)
    canvas.convert("RGB").save(PREVIEW / out_name)
    crop = canvas.crop((250, 230, 560, 390))
    crop.resize((crop.width * 2, crop.height * 2), Image.Resampling.NEAREST).save(
        PREVIEW / out_name.replace(".png", "_cell2x.png")
    )
    print(out_name, placed)


def main() -> int:
    PREVIEW.mkdir(parents=True, exist_ok=True)
    idle = matte(TEMP / "Swordmaster.jpeg")
    atk = matte(TEMP / "qingyan_attack_forward.jpg")
    idle.save(TEMP / "qingyan_idle_cutout.png")
    atk.save(TEMP / "qingyan_attack_cutout.png")
    print("idle", idle.size, "atk", atk.size)

    cap = Image.open(PREVIEW / "battle_capture.png").convert("RGBA")
    make_preview(cap, idle, "battle_qingyan_idle.png", x_bias=-4, body_h=90)
    make_preview(cap, atk, "battle_qingyan_attack.png", x_bias=-18, body_h=90)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
