#!/usr/bin/env python3
"""Compose chapter 1.1 waste-path battle background with mid-far side landmarks."""

from __future__ import annotations

from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageEnhance, ImageFilter

ROOT = Path(__file__).resolve().parents[1]
TEMP = ROOT / "temp"
PREVIEW = ROOT / "preview"
PAPER = (230, 225, 214)
GROUND = (206, 198, 184)
INK_GROUND = (176, 168, 154)
BF = (12, 70, 1268, 531)
UNIT_LEFT = 131
UNIT_RIGHT = 1155


def crop_ink(path: Path, lum_cut: int = 246) -> Image.Image:
    rgb = Image.open(path).convert("RGB")
    gray = rgb.convert("L")
    mask = gray.point(lambda v: 255 if v < lum_cut else 0)
    bbox = mask.getbbox()
    if bbox is None:
        return rgb
    l, t, r, b = bbox
    pad = 6
    w, h = rgb.size
    return rgb.crop((max(0, l - pad), max(0, t - pad), min(w, r + pad), min(h, b + pad)))


def paste_multiply(base: Image.Image, sprite: Image.Image, xy: tuple[int, int], opacity: float = 1.0) -> None:
    sprite = sprite.convert("RGB")
    x, y = xy
    w, h = sprite.size
    bw, bh = base.size
    if x >= bw or y >= bh:
        return
    src_x = 0
    src_y = 0
    if x < 0:
        src_x = -x
        w += x
        x = 0
    if y < 0:
        src_y = -y
        h += y
        y = 0
    w = min(w, bw - x)
    h = min(h, bh - y)
    if w <= 0 or h <= 0:
        return
    region = base.crop((x, y, x + w, y + h)).convert("RGB")
    ink = sprite.crop((src_x, src_y, src_x + w, src_y + h))
    multiplied = ImageChops.multiply(region, ink)
    if opacity < 0.999:
        multiplied = Image.blend(region, multiplied, opacity)
    base.paste(multiplied, (x, y))


def paste_ink(base: Image.Image, sprite: Image.Image, xy: tuple[int, int], opacity: float = 1.0) -> None:
    """Seat ink art on the ground: paper disappears, light wash stains instead of cutting out."""
    sprite = sprite.convert("RGBA")
    x, y = xy
    bw, bh = base.size
    src_x = 0
    src_y = 0
    w, h = sprite.size
    if x < 0:
        src_x = -x
        w += x
        x = 0
    if y < 0:
        src_y = -y
        h += y
        y = 0
    w = min(w, bw - x)
    h = min(h, bh - y)
    if w <= 0 or h <= 0:
        return
    piece = sprite.crop((src_x, src_y, src_x + w, src_y + h))
    region = base.crop((x, y, x + w, y + h)).convert("RGB")
    ink = piece.convert("RGB")
    multiplied = ImageChops.multiply(region, ink)
    alpha = piece.getchannel("A")
    if opacity < 0.999:
        alpha = alpha.point(lambda v: int(v * opacity))
    blended = Image.composite(multiplied, region, alpha)
    base.paste(blended, (x, y))


def fit_height(im: Image.Image, height: int) -> Image.Image:
    height = max(1, height)
    width = max(1, int(im.size[0] * height / im.size[1]))
    return im.resize((width, height), Image.Resampling.LANCZOS)


def fade_top(im: Image.Image, ramp: int) -> Image.Image:
    out = im.convert("RGB")
    overlay = Image.new("RGB", out.size, PAPER)
    mask = Image.new("L", out.size, 255)
    px = mask.load()
    w, h = out.size
    ramp = max(1, min(ramp, h))
    for y in range(ramp):
        v = int(255 * (y / ramp))
        for x in range(w):
            px[x, y] = v
    return Image.composite(out, overlay, mask)


def ground_mask(size: tuple[int, int], top: int, ramp: int) -> Image.Image:
    w, h = size
    fade = Image.new("L", (w, h), 0)
    px = fade.load()
    for y in range(h):
        if y < top:
            v = 0
        elif y < top + ramp:
            v = int(255 * ((y - top) / max(1, ramp)))
        else:
            v = 255
        for x in range(w):
            px[x, y] = v
    return fade


def matte_prop(
    path: Path,
    box: tuple[int, int, int, int],
    ground_start: float,
    wash_cut: int,
) -> Image.Image:
    rgb = Image.open(path).convert("RGB").crop(box)
    w, h = rgb.size
    px = rgb.load()
    rgba = Image.new("RGBA", (w, h))
    rp = rgba.load()
    for y in range(h):
        gy = y / max(h - 1, 1)
        for x in range(w):
            r, g, b = px[x, y]
            lum = (r + g + b) / 3.0
            if lum >= 244:
                a = 0
            elif lum >= 220:
                a = int(255 * (244 - lum) / 24)
            else:
                a = 255
            if lum > 214:
                a = int(a * max(0.0, (236 - lum) / 22.0))
            if gy >= ground_start and lum > wash_cut:
                fade = (gy - ground_start) / max(1e-6, 1.0 - ground_start)
                light = min(1.0, (lum - wash_cut) / max(1.0, 246 - wash_cut))
                a = int(a * (1.0 - 0.97 * fade * (0.30 + 0.70 * light)))
            rp[x, y] = (r, g, b, max(0, min(255, a)))
    alpha = rgba.getchannel("A").filter(ImageFilter.GaussianBlur(0.9))
    rgba.putalpha(alpha)
    bbox = rgba.getbbox()
    return rgba.crop(bbox) if bbox else rgba


def recede_prop(im: Image.Image) -> Image.Image:
    """Push a landmark into mid-far air: darker, flatter, slightly soft."""
    rgb = im.convert("RGB")
    rgb = ImageEnhance.Color(rgb).enhance(0.70)
    rgb = ImageEnhance.Contrast(rgb).enhance(0.68)
    rgb = ImageEnhance.Brightness(rgb).enhance(0.74)
    rgb = rgb.filter(ImageFilter.GaussianBlur(1.7))
    out = rgb.convert("RGBA")
    out.putalpha(im.getchannel("A").filter(ImageFilter.GaussianBlur(1.15)))
    return out


def fade_inner_edge(im: Image.Image, side: str, fade_px: int) -> Image.Image:
    out = im.copy()
    alpha = out.getchannel("A")
    px = alpha.load()
    w, h = out.size
    fade_px = max(1, min(fade_px, w // 3))
    if side == "right":
        for x in range(w - fade_px, w):
            t = (w - 1 - x) / fade_px
            for y in range(h):
                px[x, y] = int(px[x, y] * t)
    else:
        for x in range(fade_px):
            t = x / fade_px
            for y in range(h):
                px[x, y] = int(px[x, y] * t)
    out.putalpha(alpha)
    return out


def fade_prop_feet(im: Image.Image, start: float = 0.72) -> Image.Image:
    out = im.copy()
    alpha = out.getchannel("A")
    px = alpha.load()
    w, h = out.size
    y0 = int(h * start)
    span = max(1, h - y0)
    for y in range(y0, h):
        t = 1.0 - ((y - y0) / span) * 0.88
        for x in range(w):
            px[x, y] = int(px[x, y] * t)
    out.putalpha(alpha)
    return out


def contact_shadow(canvas: Image.Image, box: tuple[int, int, int, int], fill: int = 52) -> None:
    w, h = canvas.size
    shade = Image.new("L", (w, h), 0)
    draw = ImageDraw.Draw(shade)
    draw.ellipse(box, fill=fill)
    shade = shade.filter(ImageFilter.GaussianBlur(10))
    ink = Image.new("RGB", (w, h), (108, 102, 92))
    stained = ImageChops.multiply(canvas, ink)
    canvas.paste(Image.composite(stained, canvas, shade))


def paint_center_ground(canvas: Image.Image, road: Image.Image, ground_top: int) -> None:
    """Join the playfield with a faint ink floor so side props do not leave a paper seam."""
    w, h = canvas.size
    wash = Image.new("RGB", (w, h), INK_GROUND)
    mask = Image.new("L", (w, h), 0)
    px = mask.load()
    mid0 = int(w * 0.18)
    mid1 = int(w * 0.82)
    for y in range(h):
        if y < ground_top:
            vy = 0.0
        elif y < ground_top + 48:
            vy = (y - ground_top) / 48.0
        else:
            vy = 1.0
        for x in range(w):
            if x < mid0:
                hx = 0.35 + 0.65 * (x / max(1, mid0))
            elif x > mid1:
                hx = 0.35 + 0.65 * ((w - 1 - x) / max(1, w - 1 - mid1))
            else:
                hx = 1.0
            px[x, y] = int(86 * vy * hx)
    stained = Image.composite(wash, canvas, mask)
    canvas.paste(Image.blend(canvas, stained, 0.72))
    road_mid = fade_top(road.resize((w + 20, max(1, int((h - ground_top) * 0.92))), Image.Resampling.LANCZOS), 72)
    paste_multiply(canvas, road_mid, (-10, ground_top + 8), 0.46)


def paint_ink_seam(canvas: Image.Image, mid_x: int) -> None:
    w, h = canvas.size
    seam = Image.new("L", (w, h), 0)
    px = seam.load()
    half = 18
    for y in range(h):
        gy = y / max(h - 1, 1)
        strength = 18 + int(22 * gy)
        for dx in range(-half, half + 1):
            x = mid_x + dx
            if 0 <= x < w:
                fall = 1.0 - abs(dx) / half
                px[x, y] = max(px[x, y], int(strength * fall * fall))
    seam = seam.filter(ImageFilter.GaussianBlur(5))
    ink = Image.new("RGB", (w, h), (92, 88, 80))
    stained = ImageChops.multiply(canvas, ink)
    canvas.paste(Image.composite(stained, canvas, seam))


def mist_over_props(canvas: Image.Image, mist: Image.Image, tops: list[tuple[int, int, int]]) -> None:
    w, h = canvas.size
    veil = mist.resize((w, max(28, mist.size[1] // 2)), Image.Resampling.LANCZOS)
    mask = Image.new("L", (w, h), 0)
    px = mask.load()
    for x0, y0, width in tops:
        for y in range(max(0, y0), min(h, y0 + 70)):
            fall = 1.0 - (y - y0) / 70.0
            v = int(168 * max(0.0, fall))
            for x in range(max(0, x0), min(w, x0 + width)):
                px[x, y] = max(px[x, y], v)
    stained = canvas.copy()
    paste_multiply(stained, veil, (0, 0), 0.62)
    canvas.paste(Image.composite(stained, canvas, mask))


def compose_battlefield(size: tuple[int, int]) -> Image.Image:
    w, h = size
    canvas = Image.new("RGB", (w, h), PAPER)

    mist = crop_ink(TEMP / "mist.jpeg", 248)
    mist = mist.resize((w, max(1, int(mist.size[1] * w / mist.size[0]))), Image.Resampling.LANCZOS)
    paste_multiply(canvas, mist, (0, 2), 0.62)

    ground_top = int(h * 0.30)
    ground_layer = Image.new("RGB", (w, h), GROUND)
    road = crop_ink(TEMP / "1.1_village_road.jpeg", 247)
    road = ImageEnhance.Color(road).enhance(0.82)
    road = ImageEnhance.Contrast(road).enhance(0.86)
    road_h = max(1, h - ground_top + 28)
    road_near = fade_top(road.resize((w + 24, road_h), Image.Resampling.LANCZOS), 110)
    paste_multiply(ground_layer, road_near, (-12, ground_top - 10), 0.64)
    canvas = Image.composite(ground_layer, canvas, ground_mask((w, h), ground_top, 96))
    paint_center_ground(canvas, road, ground_top)

    door = recede_prop(matte_prop(TEMP / "1.1_village_door.jpeg", (180, 28, 1160, 750), 0.74, 164))
    door = fit_height(door, int(h * 0.54))
    door = fade_inner_edge(door, "right", 56)
    door = fade_prop_feet(door, 0.70)
    door_x = -int(door.size[0] * 0.10)
    door_feet = int(h * 0.56)
    door_y = door_feet - door.size[1]
    paste_ink(canvas, door, (door_x, door_y), 0.86)
    contact_shadow(
        canvas,
        (max(0, door_x + 28), door_feet - 10, min(w - 8, door_x + door.size[0] - 20), door_feet + 8),
        40,
    )

    tree = recede_prop(matte_prop(TEMP / "1.1_village_tree.jpeg", (36, 22, 548, 750), 0.70, 158))
    tree = fit_height(tree, int(h * 0.62))
    tree = fade_inner_edge(tree, "left", 48)
    tree = fade_prop_feet(tree, 0.68)
    tree_x = w - tree.size[0] + int(tree.size[0] * 0.12)
    tree_y = 0
    tree_feet = tree_y + tree.size[1]
    paste_ink(canvas, tree, (tree_x, tree_y), 0.86)
    contact_shadow(
        canvas,
        (tree_x + 10, tree_feet - 10, min(w - 4, tree_x + tree.size[0] - 14), tree_feet + 8),
        38,
    )

    paint_ink_seam(canvas, int(w * 0.42))

    mist_veil = mist.resize((w, max(36, mist.size[1] // 2)), Image.Resampling.LANCZOS)
    paste_multiply(canvas, mist_veil, (0, 0), 0.14)
    mist_over_props(
        canvas,
        mist,
        [
            (max(0, door_x), max(0, door_y + 2), door.size[0]),
            (max(0, tree_x), max(0, tree_y), tree.size[0]),
        ],
    )
    return canvas.convert("RGBA")


def main() -> int:
    PREVIEW.mkdir(parents=True, exist_ok=True)
    l, t, r, b = BF
    bg = compose_battlefield((r - l, b - t))
    bg_path = PREVIEW / "stage11_waste_path_bg.png"
    bg.convert("RGB").save(bg_path)
    print("wrote", bg_path)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
