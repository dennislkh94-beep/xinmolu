class_name BattlefieldLayout
extends RefCounted
## 戰場格幾何：半場隨敵起欄比例切分；格寬≤欄距，避免前線前推後空格蓋住角色。


static func compute(
	w: float,
	h: float,
	split_x: int,
	cols: int = BattleState.GRID_W,
	rows: int = BattleState.GRID_H
) -> Dictionary:
	split_x = clampi(split_x, 1, cols - 1)
	var ally_cols: int = split_x
	var enemy_cols: int = cols - split_x
	var pad_x: float = 16.0
	var pad_y: float = 10.0
	var gap: float = 18.0
	var usable_w: float = maxf(w - pad_x * 2.0, 80.0)
	var usable_h: float = maxf(h - pad_y * 2.0, 80.0)
	var mid_x: float = pad_x + usable_w * float(ally_cols) / float(cols)
	var ally_band: float = maxf(mid_x - pad_x - gap * 0.5, 40.0)
	var enemy_band: float = maxf(w - pad_x - mid_x - gap * 0.5, 40.0)
	var ally_pitch: float = ally_band / float(ally_cols)
	var enemy_pitch: float = enemy_band / float(enemy_cols)
	var base_cw: float = minf(minf(ally_pitch, enemy_pitch) * 0.9, 168.0)
	var base_ch: float = minf(usable_h / float(rows) * 0.82, 96.0)
	var cells: Dictionary = {}
	for y in range(rows):
		var depth: float = float(y) / float(maxi(rows - 1, 1))
		var scale_row: float = lerpf(0.9, 1.04, depth)
		var ch: float = base_ch * scale_row
		var row_y: float = pad_y + depth * (usable_h - base_ch * 1.04)
		var skew: float = (0.5 - depth) * 6.0
		for x in range(cols):
			var on_enemy: bool = x >= split_x
			var local_x: int = x if not on_enemy else x - split_x
			var pitch: float = enemy_pitch if on_enemy else ally_pitch
			var cw: float = minf(base_cw * scale_row, pitch * 0.92)
			var origin: float = pad_x if not on_enemy else mid_x + gap * 0.5
			var px: float = origin + float(local_x) * pitch + (pitch - cw) * 0.5 + skew
			px = clampf(px, pad_x * 0.25, w - cw - pad_x * 0.25)
			cells[Vector2i(x, y)] = Rect2(px, row_y, cw, ch)
	return {
		"mid_x": mid_x,
		"ally_cols": ally_cols,
		"enemy_cols": enemy_cols,
		"cells": cells,
	}
