#!/usr/bin/env python3
"""Mock a taller 2x3+3x3 battlefield with full-body Qingyan for scale review."""

from __future__ import annotations

from pathlib import Path

from PIL import Image, ImageDraw, ImageFont


W, H = 1280, 720
PAPER = (230, 225, 214, 255)
ALLY = (197, 216, 220, 255)
ENEMY = (232, 208, 200, 255)
EMPTY = (221, 216, 207, 255)
INK = (44, 47, 51, 255)
ALLY_BORDER = (58, 106, 114, 255)
ENEMY_BORDER = (168, 90, 82, 255)


def main() -> int:
    root = Path(__file__).resolve().parents[1]
    canvas = Image.new("RGBA", (W, H), PAPER)
    draw = ImageDraw.Draw(canvas)
    try:
        font = ImageFont.truetype(r"C:\Users\user\Projects\xinmolu\game\fonts\NotoSansTC-Regular.ttf", 14)
        small = ImageFont.truetype(r"C:\Users\user\Projects\xinmolu\game\fonts\NotoSansTC-Regular.ttf", 12)
    except OSError:
        font = ImageFont.load_default()
        small = font

    draw.text((16, 10), "預覽：加高格子＋無臉全身剪影（非正式掛接）", fill=INK, font=font)

    top = 48
    bottom_ui = 200
    field_h = H - top - bottom_ui
    field_w = W - 32
    cols, rows = 5, 3
    gap = 10
    cell_w = (field_w - gap * (cols - 1)) // cols
    cell_h = (field_h - gap * (rows - 1)) // rows

    idle = Image.open(root / "fullbody" / "qingyan_fullbody_idle.png").convert("RGBA")
    attack = Image.open(root / "fullbody" / "qingyan_fullbody_attack.png").convert("RGBA")
    enemy = Image.open(root / "bust" / "enemy_generic_bust.png").convert("RGBA")

    occupants = {
        (1, 1): ("ally", "青煙", idle),
        (0, 1): ("ally", "墨淵", None),
        (1, 2): ("ally", "苦葵", None),
        (2, 1): ("enemy", "腐甲屍", enemy),
        (4, 2): ("enemy", "竄影", enemy),
    }

    for y in range(rows):
        for x in range(cols):
            px = 16 + x * (cell_w + gap)
            py = top + y * (cell_h + gap)
            kind, name, sprite = occupants.get((x, y), ("empty", "", None))
            fill = ALLY if kind == "ally" else ENEMY if kind == "enemy" else EMPTY
            border = ALLY_BORDER if kind == "ally" else ENEMY_BORDER if kind == "enemy" else (168, 160, 152, 255)
            draw.rectangle((px, py, px + cell_w, py + cell_h), fill=fill, outline=border, width=2)
            if sprite is not None:
                bbox = sprite.getchannel("A").getbbox()
                cropped = sprite.crop(bbox) if bbox else sprite
                fig_h = cell_h - 26
                fig_w = max(1, int(cropped.width * fig_h / cropped.height))
                if fig_w > cell_w - 12:
                    fig_w = cell_w - 12
                    fig_h = max(1, int(cropped.height * fig_w / cropped.width))
                fitted = cropped.resize((fig_w, fig_h), Image.Resampling.LANCZOS)
                canvas.alpha_composite(fitted, (px + (cell_w - fig_w) // 2, py + cell_h - 24 - fig_h))
            if name:
                draw.text((px + 6, py + cell_h - 22), name, fill=INK, font=small)
            draw.rectangle((px + 8, py + cell_h - 8, px + cell_w - 8, py + cell_h - 4), fill=(42, 74, 58, 255))

    # Attack pose inset
    abox = attack.getchannel("A").getbbox()
    attack_c = attack.crop(abox) if abox else attack
    atk_h = 150
    atk_w = int(attack_c.width * atk_h / attack_c.height)
    canvas.alpha_composite(attack_c.resize((atk_w, atk_h), Image.Resampling.LANCZOS), (W - atk_w - 24, H - atk_h - 16))
    draw.text((W - atk_w - 24, H - atk_h - 34), "攻擊姿勢", fill=INK, font=small)

    out = root / "preview" / "tall_grid_fullbody_preview.png"
    canvas.convert("RGB").save(out)
    print("wrote", out, "cell", cell_w, cell_h)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
