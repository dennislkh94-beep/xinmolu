#!/usr/bin/env python3
"""Paste learning-pack assets onto the 1280x720 battle capture for native-scale review."""

from __future__ import annotations

from pathlib import Path

from PIL import Image


def paste(base: Image.Image, asset: Image.Image, xy: tuple[int, int], size: tuple[int, int] | None = None) -> None:
    sprite = asset.convert("RGBA")
    if size is not None:
        sprite = sprite.resize(size, Image.Resampling.LANCZOS)
    base.alpha_composite(sprite, xy)


def main() -> int:
    root = Path(__file__).resolve().parents[1]
    capture = Image.open(root / "preview" / "battle_capture.png").convert("RGBA")
    canvas = capture.copy()

    # 青煙 cell ~ x302-470 y242-304; 腐甲屍 ~ x600-750 y242-304
    paste(canvas, Image.open(root / "bust" / "qingyan_bust.png"), (352, 236), (64, 64))
    paste(canvas, Image.open(root / "bust" / "enemy_generic_bust.png"), (640, 236), (64, 64))
    paste(canvas, Image.open(root / "ui" / "status_mo.png"), (448, 244), (14, 14))
    paste(canvas, Image.open(root / "ui" / "status_wei.png"), (728, 244), (14, 14))

    paste(canvas, Image.open(root / "vfx" / "ink_slash.png"), (500, 248), (150, 74))
    paste(canvas, Image.open(root / "vfx" / "ink_hit.png"), (690, 250), (52, 52))
    paste(canvas, Image.open(root / "vfx" / "ink_crit.png"), (500, 330), (64, 64))

    paste(canvas, Image.open(root / "icons" / "skill_smoke_pierce.png"), (28, 436), (26, 26))
    paste(canvas, Image.open(root / "icons" / "skill_ask_blade.png"), (120, 436), (26, 26))
    paste(canvas, Image.open(root / "icons" / "skill_sword_focus.png"), (212, 436), (26, 26))
    # Larger icon strip so native-scale review can judge the family.
    paste(canvas, Image.open(root / "icons" / "skill_smoke_pierce.png"), (300, 468), (40, 40))
    paste(canvas, Image.open(root / "icons" / "skill_ask_blade.png"), (348, 468), (40, 40))
    paste(canvas, Image.open(root / "icons" / "skill_sword_focus.png"), (396, 468), (40, 40))

    paste(canvas, Image.open(root / "ui" / "panel_nine.png"), (1048, 148), (180, 72))

    out = root / "preview" / "battle_preview_1280.png"
    canvas.convert("RGB").save(out)
    print(f"wrote {out}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
