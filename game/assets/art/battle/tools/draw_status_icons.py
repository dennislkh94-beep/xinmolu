#!/usr/bin/env python3
"""Draw readable 32px status glyphs when generated blots collapse at game scale."""

from __future__ import annotations

from pathlib import Path

from PIL import Image, ImageDraw


XINMO = (107, 78, 110, 255)
XINMO_DEEP = (155, 61, 110, 255)
SACRIFICE = (139, 62, 50, 255)
INK = (44, 47, 51, 255)


def canvas() -> tuple[Image.Image, ImageDraw.ImageDraw]:
    im = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    return im, ImageDraw.Draw(im)


def save_mo(path: Path) -> None:
    im, d = canvas()
    d.ellipse((6, 7, 26, 26), fill=XINMO)
    d.ellipse((11, 4, 21, 14), fill=XINMO_DEEP)
    d.polygon([(16, 2), (19, 8), (13, 8)], fill=XINMO_DEEP)
    im.save(path)


def save_ya(path: Path) -> None:
    im, d = canvas()
    d.polygon([(6, 8), (26, 8), (22, 14), (10, 14)], fill=XINMO)
    d.polygon([(10, 15), (22, 15), (16, 28)], fill=XINMO_DEEP)
    im.save(path)


def save_wei(path: Path) -> None:
    im, d = canvas()
    d.polygon([(16, 3), (29, 27), (3, 27)], fill=SACRIFICE)
    d.rectangle((14, 11, 18, 19), fill=(245, 237, 232, 255))
    d.rectangle((14, 21, 18, 24), fill=(245, 237, 232, 255))
    im.save(path)


if __name__ == "__main__":
    ui = Path(__file__).resolve().parents[1] / "ui"
    save_mo(ui / "status_mo.png")
    save_ya(ui / "status_ya.png")
    save_wei(ui / "status_wei.png")
    print("wrote status icons")
