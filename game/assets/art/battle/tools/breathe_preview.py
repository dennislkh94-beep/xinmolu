#!/usr/bin/env python3
"""Build a simple idle-breathe GIF by scaling the full-body sprite from the feet."""

from __future__ import annotations

from pathlib import Path

from PIL import Image


def scale_from_feet(src: Image.Image, scale_y: float) -> Image.Image:
    bbox = src.getchannel("A").getbbox()
    cropped = src.crop(bbox) if bbox else src
    w, h = cropped.size
    nh = max(1, int(round(h * scale_y)))
    scaled = cropped.resize((w, nh), Image.Resampling.LANCZOS)
    canvas = Image.new("RGBA", src.size, (0, 0, 0, 0))
    x = (src.width - w) // 2
    y = src.height - 8 - nh
    canvas.alpha_composite(scaled, (x, y))
    return canvas


def main() -> int:
    root = Path(__file__).resolve().parents[1]
    src = Image.open(root / "fullbody" / "qingyan_fullbody_idle.png").convert("RGBA")
    frames = [
        scale_from_feet(src, 1.00),
        scale_from_feet(src, 1.015),
        scale_from_feet(src, 1.03),
        scale_from_feet(src, 1.015),
    ]
    out = root / "preview" / "qingyan_breathe.gif"
    frames[0].save(out, save_all=True, append_images=frames[1:], duration=240, loop=0, disposal=2)
    frames[2].save(root / "preview" / "qingyan_breathe_peak.png")
    print("wrote", out)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
